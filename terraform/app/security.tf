# Who may connect to whom. Each tier only accepts traffic from the one before it. floci
# stores these rules but doesn't enforce them, so the tests are what checks them.
locals {
  rule_tags = {
    AppRole    = "network-rule"
    AppPurpose = "Who may connect to whom"
  }

  security_group_ids = {
    alb      = module.load_balancer.security_group_id
    web      = module.service["web"].security_group_id
    api      = module.service["api"].security_group_id
    worker   = module.service["worker"].security_group_id
    database = module.database.security_group_id
  }

  # Who connects to whom, and on which port. Both the inbound and the outbound rules come
  # from this, so they always match.
  connections = {
    alb-to-web         = { from = "alb", to = "web", port = local.services.web.port }
    alb-to-api         = { from = "alb", to = "api", port = local.services.api.port }
    api-to-database    = { from = "api", to = "database", port = module.database.port }
    worker-to-database = { from = "worker", to = "database", port = module.database.port }
  }
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  for_each = {
    https = local.https_port
    http  = local.http_port # Only redirects to HTTPS
  }

  description       = "${upper(each.key)} from anywhere"
  security_group_id = local.security_group_ids.alb
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = "0.0.0.0/0"

  tags = merge(local.rule_tags, { Name = "${local.name}-alb-from-internet-${each.key}" })
}

resource "aws_vpc_security_group_ingress_rule" "tier" {
  # checkov:skip=CKV_AWS_260:Allows the load balancer's security group, not the internet
  for_each = local.connections

  description                  = "From the ${each.value.from} tier"
  security_group_id            = local.security_group_ids[each.value.to]
  referenced_security_group_id = local.security_group_ids[each.value.from]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port

  tags = merge(local.rule_tags, { Name = "${local.name}-${each.value.to}-from-${each.value.from}" })
}

# The database has no outbound rules because it never opens connections.
resource "aws_vpc_security_group_egress_rule" "tier" {
  for_each = local.connections

  description                  = "To the ${each.value.to} tier"
  security_group_id            = local.security_group_ids[each.value.from]
  referenced_security_group_id = local.security_group_ids[each.value.to]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port

  tags = merge(local.rule_tags, { Name = "${local.name}-${each.value.from}-to-${each.value.to}" })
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

  tags = merge(local.rule_tags, { Name = "${local.name}-${each.key}-to-endpoint" })
}

resource "aws_vpc_security_group_egress_rule" "s3" {
  for_each = local.services

  description       = "To S3, where ECR keeps image layers"
  security_group_id = local.security_group_ids[each.key]
  prefix_list_id    = local.networking.s3_prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  tags = merge(local.rule_tags, { Name = "${local.name}-${each.key}-to-s3" })
}
