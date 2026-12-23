# Tests the network design against a mocked AWS. Needs neither floci nor Docker.

mock_provider "aws" {
  # Known IDs, so the tests can tell the subnets and route tables apart.
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = { account_id = "000000000000" }
  }

  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }

  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }

  override_resource {
    target = aws_security_group.endpoint
    values = { id = "sg-endpoint" }
  }

  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1e"]
    }
  }

  override_resource {
    target = aws_vpc.this
    values = {
      id                     = "vpc-main"
      default_route_table_id = "rtb-default"
      default_network_acl_id = "acl-default"
    }
  }

  override_resource {
    target = aws_internet_gateway.this
    values = { id = "igw-main" }
  }

  override_resource {
    target = aws_eip.nat
    values = { id = "eipalloc-nat" }
  }

  override_resource {
    target = aws_nat_gateway.this
    values = { id = "nat-main" }
  }

  override_resource {
    target = aws_route_table.public
    values = { id = "rtb-public" }
  }

  override_resource {
    target = aws_route_table.private
    values = { id = "rtb-private" }
  }

  override_resource {
    target = aws_route_table.database
    values = { id = "rtb-database" }
  }

  override_resource {
    target = aws_subnet.public["us-east-1a"]
    values = { id = "subnet-public-a" }
  }

  override_resource {
    target = aws_subnet.public["us-east-1b"]
    values = { id = "subnet-public-b" }
  }

  override_resource {
    target = aws_subnet.private["us-east-1a"]
    values = { id = "subnet-private-a" }
  }

  override_resource {
    target = aws_subnet.private["us-east-1b"]
    values = { id = "subnet-private-b" }
  }

  override_resource {
    target = aws_subnet.database["us-east-1a"]
    values = { id = "subnet-database-a" }
  }

  override_resource {
    target = aws_subnet.database["us-east-1b"]
    values = { id = "subnet-database-b" }
  }
}

variables {
  name                    = "main"
  vpc_cidr_block          = "10.0.0.0/16"
  availability_zone_count = 2
  interface_endpoints     = ["ecr.api", "logs"]
  tags                    = { Environment = "test" }
}

run "subnets" {
  command = plan

  # Exact ranges, because a changed range replaces the subnet and everything in it.
  # They are also all different /24s, so they can't overlap.
  assert {
    condition = { for az, subnet in aws_subnet.private : az => subnet.cidr_block } == {
      "us-east-1a" = "10.0.0.0/24"
      "us-east-1b" = "10.0.1.0/24"
    }
    error_message = "The private subnets should be 10.0.0.0/24 and 10.0.1.0/24."
  }

  assert {
    condition = { for az, subnet in aws_subnet.public : az => subnet.cidr_block } == {
      "us-east-1a" = "10.0.4.0/24"
      "us-east-1b" = "10.0.5.0/24"
    }
    error_message = "The public subnets should be 10.0.4.0/24 and 10.0.5.0/24."
  }

  assert {
    condition = { for az, subnet in aws_subnet.database : az => subnet.cidr_block } == {
      "us-east-1a" = "10.0.8.0/24"
      "us-east-1b" = "10.0.9.0/24"
    }
    error_message = "The database subnets should be 10.0.8.0/24 and 10.0.9.0/24."
  }

  assert {
    condition = alltrue(flatten([
      for tier in [aws_subnet.public, aws_subnet.private, aws_subnet.database] : [
        for az, subnet in tier : subnet.availability_zone == az && subnet.vpc_id == "vpc-main"
      ]
    ]))
    error_message = "Every subnet should be in this VPC, in the zone it is named after."
  }

  assert {
    condition = (
      output.public_subnet_ids == ["subnet-public-a", "subnet-public-b"] &&
      output.private_subnet_ids == ["subnet-private-a", "subnet-private-b"] &&
      output.database_subnet_ids == ["subnet-database-a", "subnet-database-b"]
    )
    error_message = "Each output should list its own tier's subnets, in zone order."
  }

  assert {
    condition = (
      aws_db_subnet_group.database.name == "main" &&
      aws_db_subnet_group.database.description == "Database subnet group for main" &&
      aws_db_subnet_group.database.subnet_ids == toset(["subnet-database-a", "subnet-database-b"])
    )
    error_message = "The subnet group should keep its name and hold only the database subnets."
  }
}

run "four_zones" {
  command = plan

  variables {
    availability_zone_count = 4
  }

  # The most zones allowed. One tier's ranges must stop before the next tier's start.
  assert {
    condition = (
      [for az in local.azs : aws_subnet.private[az].cidr_block] == ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"] &&
      [for az in local.azs : aws_subnet.public[az].cidr_block] == ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24", "10.0.7.0/24"] &&
      [for az in local.azs : aws_subnet.database[az].cidr_block] == ["10.0.8.0/24", "10.0.9.0/24", "10.0.10.0/24", "10.0.11.0/24"]
    )
    error_message = "Four zones should fill each tier's range without overlapping the next."
  }
}

run "routing" {
  command = plan

  assert {
    condition = (
      aws_route.public_internet_gateway.route_table_id == "rtb-public" &&
      aws_route.public_internet_gateway.destination_cidr_block == "0.0.0.0/0" &&
      aws_route.public_internet_gateway.gateway_id == "igw-main"
    )
    error_message = "The public subnets should reach the internet through the internet gateway."
  }

  assert {
    condition = (
      aws_route.private_nat_gateway.route_table_id == "rtb-private" &&
      aws_route.private_nat_gateway.destination_cidr_block == "0.0.0.0/0" &&
      aws_route.private_nat_gateway.nat_gateway_id == "nat-main"
    )
    error_message = "The private subnets should reach the internet through the NAT gateway."
  }

  assert {
    condition = (
      aws_nat_gateway.this.subnet_id == "subnet-public-a" &&
      aws_nat_gateway.this.allocation_id == "eipalloc-nat"
    )
    error_message = "The NAT gateway should be in the first public subnet, with the reserved address."
  }

  assert {
    condition = (
      { for az, a in aws_route_table_association.public : az => [a.subnet_id, a.route_table_id] } == {
        "us-east-1a" = ["subnet-public-a", "rtb-public"]
        "us-east-1b" = ["subnet-public-b", "rtb-public"]
      } &&
      { for az, a in aws_route_table_association.private : az => [a.subnet_id, a.route_table_id] } == {
        "us-east-1a" = ["subnet-private-a", "rtb-private"]
        "us-east-1b" = ["subnet-private-b", "rtb-private"]
      }
    )
    error_message = "The public and private subnets should each use their own tier's route table."
  }

  # Sharing the private route table would give the database a route through the NAT gateway.
  assert {
    condition = { for az, a in aws_route_table_association.database : az => [a.subnet_id, a.route_table_id] } == {
      "us-east-1a" = ["subnet-database-a", "rtb-database"]
      "us-east-1b" = ["subnet-database-b", "rtb-database"]
    }
    error_message = "The database subnets need a route table of their own."
  }

  assert {
    condition = (
      length(aws_route_table.database.route) == 0 &&
      !contains([
        aws_route.public_internet_gateway.route_table_id,
        aws_route.private_nat_gateway.route_table_id,
      ], output.database_route_table_id)
    )
    error_message = "The database subnets must have no route to the internet."
  }
}

run "endpoints" {
  command = plan

  assert {
    condition = { for name, endpoint in aws_vpc_endpoint.interface : name => endpoint.service_name } == {
      "ecr.api" = "com.amazonaws.us-east-1.ecr.api"
      "logs"    = "com.amazonaws.us-east-1.logs"
    }
    error_message = "There should be one endpoint for each service asked for."
  }

  assert {
    condition = alltrue([
      for endpoint in aws_vpc_endpoint.interface :
      endpoint.private_dns_enabled &&
      endpoint.security_group_ids == toset(["sg-endpoint"]) &&
      endpoint.subnet_ids == toset([for subnet in aws_subnet.private : subnet.id])
    ])
    error_message = "Endpoints belong in the private subnets, with their own security group and private DNS."
  }

  assert {
    condition     = aws_vpc_endpoint.s3.route_table_ids == toset([aws_route_table.private.id])
    error_message = "Only the private route table should lead to S3."
  }

  assert {
    condition = alltrue([
      for statement in data.aws_iam_policy_document.s3.statement :
      statement.resources == toset(["arn:aws:s3:::prod-us-east-1-starport-layer-bucket/*"]) ||
      anytrue([for c in statement.condition : c.variable == "aws:ResourceAccount" && c.values == tolist(["000000000000"])])
    ])
    error_message = "The S3 endpoint should lead only to ECR's image layers and this account's buckets."
  }

  assert {
    condition     = aws_vpc_endpoint.s3.policy == data.aws_iam_policy_document.s3.json
    error_message = "The S3 endpoint must use its policy."
  }

  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.endpoint.cidr_ipv4 == "10.0.0.0/16" &&
      aws_vpc_security_group_ingress_rule.endpoint.ip_protocol == "tcp" &&
      aws_vpc_security_group_ingress_rule.endpoint.from_port == 443 &&
      aws_vpc_security_group_ingress_rule.endpoint.to_port == 443
    )
    error_message = "Endpoints should accept only HTTPS from inside the VPC."
  }
}

run "defaults" {
  command = plan

  assert {
    condition = (
      aws_default_route_table.this.default_route_table_id == "rtb-default" &&
      length(aws_default_route_table.this.route) == 0
    )
    error_message = "The default route table must have no routes."
  }

  assert {
    condition = (
      aws_default_security_group.this.vpc_id == "vpc-main" &&
      length(aws_default_security_group.this.ingress) == 0 &&
      length(aws_default_security_group.this.egress) == 0
    )
    error_message = "The default security group must have no rules."
  }

  # Every subnet uses this ACL, so a missing rule would cut off the whole network.
  assert {
    condition = alltrue([
      for rules in [aws_default_network_acl.this.ingress, aws_default_network_acl.this.egress] :
      length(rules) == 2 &&
      alltrue([for rule in rules : rule.action == "allow" && rule.protocol == "-1"]) &&
      anytrue([for rule in rules : rule.rule_no == 100 && rule.cidr_block == "0.0.0.0/0"]) &&
      anytrue([for rule in rules : rule.rule_no == 101 && rule.ipv6_cidr_block == "::/0"])
    ])
    error_message = "The default network ACL should allow all IPv4 and IPv6 traffic both ways."
  }

  assert {
    condition     = aws_vpc.this.enable_dns_hostnames && aws_vpc.this.enable_dns_support
    error_message = "The VPC needs DNS names, or the app can't find the database."
  }
}

run "tags" {
  command = plan

  # The names the live resources have. The other tags come from the caller.
  assert {
    condition = {
      vpc              = aws_vpc.this.tags
      internet_gateway = aws_internet_gateway.this.tags
      eip              = aws_eip.nat.tags
      nat_gateway      = aws_nat_gateway.this.tags
      public_table     = aws_route_table.public.tags
      private_table    = aws_route_table.private.tags
      database_table   = aws_route_table.database.tags
      subnet_group     = aws_db_subnet_group.database.tags
      default_table    = aws_default_route_table.this.tags
      default_group    = aws_default_security_group.this.tags
      default_acl      = aws_default_network_acl.this.tags
      } == {
      vpc              = tomap({ Environment = "test", Name = "main" })
      internet_gateway = tomap({ Environment = "test", Name = "main" })
      eip              = tomap({ Environment = "test", Name = "main-us-east-1a" })
      nat_gateway      = tomap({ Environment = "test", Name = "main-us-east-1a" })
      public_table     = tomap({ Environment = "test", Name = "main-public" })
      private_table    = tomap({ Environment = "test", Name = "main-private" })
      database_table   = tomap({ Environment = "test", Name = "main-db" })
      subnet_group     = tomap({ Environment = "test", Name = "main" })
      default_table    = tomap({ Environment = "test", Name = "main-default" })
      default_group    = tomap({ Environment = "test", Name = "main-default" })
      default_acl      = tomap({ Environment = "test", Name = "main-default" })
    }
    error_message = "A resource lost its Name tag or the caller's tags."
  }

  assert {
    condition = alltrue([
      for az in ["us-east-1a", "us-east-1b"] :
      aws_subnet.public[az].tags == tomap({ Environment = "test", Name = "main-public-${az}" }) &&
      aws_subnet.private[az].tags == tomap({ Environment = "test", Name = "main-private-${az}" }) &&
      aws_subnet.database[az].tags == tomap({ Environment = "test", Name = "main-db-${az}" })
    ])
    error_message = "A subnet lost its Name tag or the caller's tags."
  }
}

run "rejects_a_small_range_and_one_zone" {
  command = plan

  variables {
    vpc_cidr_block          = "10.0.0.0/24"
    availability_zone_count = 1
  }

  expect_failures = [
    var.vpc_cidr_block,
    var.availability_zone_count,
  ]
}

run "rejects_an_invalid_range_and_five_zones" {
  command = plan

  variables {
    vpc_cidr_block          = "10.0.0.256/16"
    availability_zone_count = 5
  }

  expect_failures = [
    var.vpc_cidr_block,
    var.availability_zone_count,
  ]
}

run "rejects_uppercase_name" {
  command = plan

  variables {
    name = "Main"
  }

  expect_failures = [var.name]
}

run "rejects_reserved_name" {
  command = plan

  variables {
    name = "default"
  }

  expect_failures = [var.name]
}
