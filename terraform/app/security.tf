# Each tier only accepts traffic from the one before it. floci stores these
# rules but doesn't enforce them on the load balancer or database.
resource "aws_security_group" "tier" {
  # checkov:skip=CKV2_AWS_5:The ECS services use these, but checkov can't follow each.key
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
  description       = "HTTP from anywhere"
  security_group_id = aws_security_group.tier["alb"].id
  ip_protocol       = "tcp"
  from_port         = local.listener_port
  to_port           = local.listener_port
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "tier" {
  # checkov:skip=CKV_AWS_260:Allows the load balancer's security group, not the internet
  for_each = {
    web      = { from = "alb", port = local.services.web.port }
    api      = { from = "alb", port = local.services.api.port }
    database = { from = "api", port = 5432 }
  }

  description                  = "From the ${each.value.from} tier"
  security_group_id            = aws_security_group.tier[each.key].id
  referenced_security_group_id = aws_security_group.tier[each.value.from].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

# The database has no outbound rule because it never opens connections.
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = toset(["alb", "web", "api"])

  description       = "Any outbound traffic"
  security_group_id = aws_security_group.tier[each.key].id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
