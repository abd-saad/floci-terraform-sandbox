# Each tier only accepts traffic from the one before it. floci stores these
# rules but doesn't enforce them on the load balancer or database.
resource "aws_security_group" "tier" {
  for_each = {
    alb      = "Load balancer: public HTTP"
    web      = "Web tier: from the load balancer"
    api      = "API tier: from the load balancer"
    database = "Database tier: from the API"
  }

  name        = "${local.name}-${each.key}"
  description = each.value
  vpc_id      = local.networking.vpc_id
  tags        = merge(local.tags, { Name = "${local.name}-${each.key}" })
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  security_group_id = aws_security_group.tier["alb"].id
  ip_protocol       = "tcp"
  from_port         = local.listener_port
  to_port           = local.listener_port
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "tier" {
  for_each = {
    web      = { from = "alb", port = local.services.web.port }
    api      = { from = "alb", port = local.services.api.port }
    database = { from = "api", port = 5432 }
  }

  security_group_id            = aws_security_group.tier[each.key].id
  referenced_security_group_id = aws_security_group.tier[each.value.from].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

# The database has no outbound rule because it never opens connections.
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = toset(["alb", "web", "api"])

  security_group_id = aws_security_group.tier[each.key].id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
