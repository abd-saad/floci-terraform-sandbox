data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.availability_zone_count)

  # Each tier has room for four /24 subnets. Changing a number replaces the subnet.
  private_subnets  = { for k, az in local.azs : az => cidrsubnet(var.vpc_cidr_block, 8, k) }
  public_subnets   = { for k, az in local.azs : az => cidrsubnet(var.vpc_cidr_block, 8, k + 4) }
  database_subnets = { for k, az in local.azs : az => cidrsubnet(var.vpc_cidr_block, 8, k + 8) }
}

resource "aws_vpc" "this" {
  # checkov:skip=CKV2_AWS_11:Flow logs need a log store that nobody would read in this sandbox
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.tags, { Name = var.name })
}

# Public tier: reaches the internet directly.

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = var.name })
}

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = merge(var.tags, { Name = "${var.name}-public-${each.key}" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-public" })
}

resource "aws_route" "public_internet_gateway" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id

  timeouts {
    create = "5m"
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Private tier: reaches the internet through one shared NAT gateway, in the first zone.

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(var.tags, { Name = "${var.name}-${local.azs[0]}" })

  # The address needs the internet gateway, but doesn't refer to it.
  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[local.azs[0]].id

  tags = merge(var.tags, { Name = "${var.name}-${local.azs[0]}" })

  # Same reason as the address.
  depends_on = [aws_internet_gateway.this]
}

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = merge(var.tags, { Name = "${var.name}-private-${each.key}" })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-private" })
}

resource "aws_route" "private_nat_gateway" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id

  timeouts {
    create = "5m"
  }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Database tier: a separate route table keeps it off the internet. Never add a route to it.

resource "aws_subnet" "database" {
  for_each = local.database_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = merge(var.tags, { Name = "${var.name}-db-${each.key}" })
}

resource "aws_route_table" "database" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-db" })
}

resource "aws_route_table_association" "database" {
  for_each = aws_subnet.database

  subnet_id      = each.value.id
  route_table_id = aws_route_table.database.id
}

resource "aws_db_subnet_group" "database" {
  name        = var.name
  description = "Database subnet group for ${var.name}"
  subnet_ids  = [for az in local.azs : aws_subnet.database[az].id]

  tags = merge(var.tags, { Name = var.name })
}

# AWS creates these three with every VPC. Terraform manages them so that they stay as they
# are here: anything that isn't given a route table or security group gets no access.

resource "aws_default_route_table" "this" {
  default_route_table_id = aws_vpc.this.default_route_table_id

  # An empty list removes routes added by hand. Leaving it out would ignore them.
  route = []

  timeouts {
    create = "5m"
    update = "5m"
  }

  tags = merge(var.tags, { Name = "${var.name}-default" })
}

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  # Same reason as the routes above.
  ingress = []
  egress  = []

  tags = merge(var.tags, { Name = "${var.name}-default" })
}

# Allows everything, as AWS sets it up. Security groups do the filtering.
resource "aws_default_network_acl" "this" {
  default_network_acl_id = aws_vpc.this.default_network_acl_id

  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "-1"
    from_port  = 0
    to_port    = 0
    cidr_block = "0.0.0.0/0"
  }

  ingress {
    rule_no         = 101
    action          = "allow"
    protocol        = "-1"
    from_port       = 0
    to_port         = 0
    ipv6_cidr_block = "::/0"
  }

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "-1"
    from_port  = 0
    to_port    = 0
    cidr_block = "0.0.0.0/0"
  }

  egress {
    rule_no         = 101
    action          = "allow"
    protocol        = "-1"
    from_port       = 0
    to_port         = 0
    ipv6_cidr_block = "::/0"
  }

  tags = merge(var.tags, { Name = "${var.name}-default" })

  # AWS puts every new subnet in this ACL, so the list changes outside Terraform.
  lifecycle {
    ignore_changes = [subnet_ids]
  }
}
