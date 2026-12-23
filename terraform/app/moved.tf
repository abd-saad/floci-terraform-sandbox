# These resources used to be in a single module, modules/app.
moved {
  from = module.app.aws_ecs_cluster.this
  to   = aws_ecs_cluster.this
}

moved {
  from = module.app.aws_vpc_security_group_ingress_rule.tier
  to   = aws_vpc_security_group_ingress_rule.tier
}

moved {
  from = module.app.aws_db_instance.this
  to   = module.database.aws_db_instance.this
}

moved {
  from = module.app.aws_security_group.tier["database"]
  to   = module.database.aws_security_group.this
}

moved {
  from = module.app.aws_lb.this
  to   = module.load_balancer.aws_lb.this
}

moved {
  from = module.app.aws_security_group.tier["alb"]
  to   = module.load_balancer.aws_security_group.this
}

moved {
  from = module.app.aws_lb_target_group.service
  to   = module.load_balancer.aws_lb_target_group.service
}

moved {
  from = module.app.aws_lb_listener.http
  to   = module.load_balancer.aws_lb_listener.http
}

moved {
  from = module.app.aws_lb_listener_rule.api
  to   = module.load_balancer.aws_lb_listener_rule.service["api"]
}

moved {
  from = module.app.aws_ecr_repository.app["web"]
  to   = module.service["web"].aws_ecr_repository.this
}

moved {
  from = module.app.terraform_data.image["web"]
  to   = module.service["web"].terraform_data.image
}

moved {
  from = module.app.aws_cloudwatch_log_group.service["web"]
  to   = module.service["web"].aws_cloudwatch_log_group.this
}

moved {
  from = module.app.aws_security_group.tier["web"]
  to   = module.service["web"].aws_security_group.this
}

moved {
  from = module.app.aws_ecs_task_definition.service["web"]
  to   = module.service["web"].aws_ecs_task_definition.this
}

moved {
  from = module.app.aws_ecs_service.service["web"]
  to   = module.service["web"].aws_ecs_service.this
}

moved {
  from = module.app.aws_ecr_repository.app["api"]
  to   = module.service["api"].aws_ecr_repository.this
}

moved {
  from = module.app.terraform_data.image["api"]
  to   = module.service["api"].terraform_data.image
}

moved {
  from = module.app.aws_cloudwatch_log_group.service["api"]
  to   = module.service["api"].aws_cloudwatch_log_group.this
}

moved {
  from = module.app.aws_security_group.tier["api"]
  to   = module.service["api"].aws_security_group.this
}

moved {
  from = module.app.aws_ecs_task_definition.service["api"]
  to   = module.service["api"].aws_ecs_task_definition.this
}

moved {
  from = module.app.aws_ecs_service.service["api"]
  to   = module.service["api"].aws_ecs_service.this
}

# The rules used to be named after the tier they lead to.
moved {
  from = aws_vpc_security_group_ingress_rule.tier["web"]
  to   = aws_vpc_security_group_ingress_rule.tier["alb-to-web"]
}

moved {
  from = aws_vpc_security_group_ingress_rule.tier["api"]
  to   = aws_vpc_security_group_ingress_rule.tier["alb-to-api"]
}

moved {
  from = aws_vpc_security_group_ingress_rule.tier["database"]
  to   = aws_vpc_security_group_ingress_rule.tier["api-to-database"]
}

moved {
  from = aws_vpc_security_group_egress_rule.tier["web"]
  to   = aws_vpc_security_group_egress_rule.tier["alb-to-web"]
}

moved {
  from = aws_vpc_security_group_egress_rule.tier["api"]
  to   = aws_vpc_security_group_egress_rule.tier["alb-to-api"]
}

moved {
  from = aws_vpc_security_group_egress_rule.tier["database"]
  to   = aws_vpc_security_group_egress_rule.tier["api-to-database"]
}

# HTTPS got a rule of its own.
moved {
  from = aws_vpc_security_group_ingress_rule.public
  to   = aws_vpc_security_group_ingress_rule.public["http"]
}
