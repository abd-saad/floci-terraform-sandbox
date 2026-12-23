# Who may connect to whom. Each tier only accepts traffic from the one before it. floci
# stores these rules but doesn't enforce them, so the tests are what checks them.
locals {
  security_group_ids = {
    alb      = module.load_balancer.security_group_id
    web      = module.service["web"].security_group_id
    api      = module.service["api"].security_group_id
    database = module.database.security_group_id
  }

  # Who connects to each tier, and on which port. Both the inbound and the outbound rules
  # come from this, so they always match.
  connections = {
    web      = { from = "alb", port = local.services.web.port }
    api      = { from = "alb", port = local.services.api.port }
    database = { from = "api", port = module.database.port }
  }
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  description       = "HTTP from anywhere"
  security_group_id = local.security_group_ids.alb
  ip_protocol       = "tcp"
  from_port         = local.listener_port
  to_port           = local.listener_port
  cidr_ipv4         = "0.0.0.0/0"

  tags = { Name = "${local.name}-alb-from-internet" }
}

resource "aws_vpc_security_group_ingress_rule" "tier" {
  # checkov:skip=CKV_AWS_260:Allows the load balancer's security group, not the internet
  for_each = local.connections

  description                  = "From the ${each.value.from} tier"
  security_group_id            = local.security_group_ids[each.key]
  referenced_security_group_id = local.security_group_ids[each.value.from]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port

  tags = { Name = "${local.name}-${each.key}-from-${each.value.from}" }
}

# The database has no outbound rules because it never opens connections.
resource "aws_vpc_security_group_egress_rule" "tier" {
  for_each = local.connections

  description                  = "To the ${each.key} tier"
  security_group_id            = local.security_group_ids[each.value.from]
  referenced_security_group_id = local.security_group_ids[each.key]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port

  tags = { Name = "${local.name}-${each.value.from}-to-${each.key}" }
}

# ECS pulls images, writes logs and reads secrets from inside each service's network.
resource "aws_vpc_security_group_egress_rule" "endpoint" {
  for_each = local.services

  description                  = "To AWS services, through the VPC endpoints"
  security_group_id            = local.security_group_ids[each.key]
  referenced_security_group_id = local.networking.endpoint_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443

  tags = { Name = "${local.name}-${each.key}-to-endpoint" }
}

resource "aws_vpc_security_group_egress_rule" "s3" {
  for_each = local.services

  description       = "To S3, where ECR keeps image layers"
  security_group_id = local.security_group_ids[each.key]
  prefix_list_id    = local.networking.s3_prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  tags = { Name = "${local.name}-${each.key}-to-s3" }
}
