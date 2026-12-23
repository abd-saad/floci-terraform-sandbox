output "arn" {
  description = "ARN of the load balancer"
  value       = aws_lb.this.arn
}

output "security_group_id" {
  description = "ID of the load balancer's security group. It has no rules of its own"
  value       = aws_security_group.this.id
}

output "https_port" {
  description = "Port that serves the app"
  value       = aws_lb_listener.https.port
}

output "http_port" {
  description = "Port that only redirects to the HTTPS port"
  value       = aws_lb_listener.http.port
}

output "subnet_ids" {
  description = "IDs of the subnets the load balancer is in"
  value       = aws_lb.this.subnets
}

output "target_group_arns" {
  description = "ARN of each service's target group, by service name"
  value       = { for name, group in aws_lb_target_group.service : name => group.arn }

  # ECS refuses a target group that no load balancer uses yet. A target group is only in
  # use once the listener or a rule forwards to it, so callers must wait for those too.
  depends_on = [
    aws_lb_listener.https,
    aws_lb_listener_rule.service,
  ]
}

output "default_target_group_arn" {
  description = "ARN of the target group that gets every request no path pattern matches"
  value       = aws_lb_listener.https.default_action[0].target_group_arn
}

output "path_patterns" {
  description = "Path patterns that lead to each service, by service name"
  value       = { for name, rule in aws_lb_listener_rule.service : name => one(one(rule.condition).path_pattern).values }
}
