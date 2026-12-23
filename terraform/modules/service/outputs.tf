output "image" {
  description = "Address of the deployed image in ECR"
  value       = local.image

  # Whoever uses the address can count on the image being there.
  depends_on = [terraform_data.image]
}

output "repository_url" {
  description = "Address of the ECR repository, without a tag"
  value       = aws_ecr_repository.this.repository_url
}

output "log_group_name" {
  description = "Name of the log group the containers write to"
  value       = aws_cloudwatch_log_group.this.name
}

output "security_group_id" {
  description = "ID of the service's security group, for the caller to attach rules to"
  value       = aws_security_group.this.id
}

output "subnet_ids" {
  description = "IDs of the subnets the containers run in"
  value       = aws_ecs_service.this.network_configuration[0].subnets
}

output "service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.this.name
}

output "task_definition_arn" {
  description = "ARN of the task definition revision the service runs"
  value       = aws_ecs_task_definition.this.arn
}

output "secret_names" {
  description = "Names of the environment variables that ECS fills with secrets"

  # AWS leaves out an empty list, so a service without secrets has no `secrets` at all.
  value = [
    for secret in try(jsondecode(aws_ecs_task_definition.this.container_definitions)[0].secrets, []) : secret.name
  ]
}

output "execution_role_arn" {
  description = "ARN of the role ECS uses to start the containers"
  value       = aws_ecs_task_definition.this.execution_role_arn
}

output "task_role_arn" {
  description = "ARN of the role the containers use themselves, or null if they have none"
  value       = aws_ecs_task_definition.this.task_role_arn
}
