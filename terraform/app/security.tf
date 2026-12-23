# Who may connect to whom. Each tier only accepts traffic from the one before it. floci
# stores these rules but doesn't enforce them, so the tests are what checks them.
locals {
  security_group_ids = {
    alb      = module.load_balancer.security_group_id
    web      = module.service["web"].security_group_id
    api      = module.service["api"].security_group_id
    database = module.database.security_group_id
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
  for_each = {
    web      = { from = "alb", port = local.services.web.port }
    api      = { from = "alb", port = local.services.api.port }
    database = { from = "api", port = module.database.port }
  }

  description                  = "From the ${each.value.from} tier"
  security_group_id            = local.security_group_ids[each.key]
  referenced_security_group_id = local.security_group_ids[each.value.from]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port

  tags = { Name = "${local.name}-${each.key}-from-${each.value.from}" }
}

# The database has no outbound rule because it never opens connections.
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = toset(["alb", "web", "api"])

  description       = "Any outbound traffic"
  security_group_id = local.security_group_ids[each.key]
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
