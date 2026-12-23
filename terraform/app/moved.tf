# The app's resources used to be in this stack directly. These blocks tell Terraform they
# moved into the module, so state from before the move isn't destroyed and recreated.
moved {
  from = aws_lb.this
  to   = module.app.aws_lb.this
}

moved {
  from = aws_lb_target_group.service
  to   = module.app.aws_lb_target_group.service
}

moved {
  from = aws_lb_listener.http
  to   = module.app.aws_lb_listener.http
}

moved {
  from = aws_lb_listener_rule.api
  to   = module.app.aws_lb_listener_rule.api
}

moved {
  from = aws_db_instance.this
  to   = module.app.aws_db_instance.this
}

moved {
  from = aws_iam_role.execution
  to   = module.app.aws_iam_role.execution
}

moved {
  from = aws_iam_role_policy_attachment.execution
  to   = module.app.aws_iam_role_policy_attachment.execution
}

moved {
  from = aws_iam_role_policy.database_secret
  to   = module.app.aws_iam_role_policy.database_secret
}

moved {
  from = aws_cloudwatch_log_group.service
  to   = module.app.aws_cloudwatch_log_group.service
}

moved {
  from = aws_ecs_cluster.this
  to   = module.app.aws_ecs_cluster.this
}

moved {
  from = aws_ecs_task_definition.service
  to   = module.app.aws_ecs_task_definition.service
}

moved {
  from = aws_ecs_service.service
  to   = module.app.aws_ecs_service.service
}

moved {
  from = aws_ecr_repository.app
  to   = module.app.aws_ecr_repository.app
}

moved {
  from = terraform_data.image
  to   = module.app.terraform_data.image
}

moved {
  from = aws_security_group.tier
  to   = module.app.aws_security_group.tier
}

moved {
  from = aws_vpc_security_group_ingress_rule.public
  to   = module.app.aws_vpc_security_group_ingress_rule.public
}

moved {
  from = aws_vpc_security_group_ingress_rule.tier
  to   = module.app.aws_vpc_security_group_ingress_rule.tier
}

moved {
  from = aws_vpc_security_group_egress_rule.all
  to   = module.app.aws_vpc_security_group_egress_rule.all
}
