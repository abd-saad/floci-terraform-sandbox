output "app_url" {
  description = "Address of the app, through the load balancer"
  value       = "http://localhost:${local.listener_port}"
}

output "database_endpoint" {
  description = "Database address, reachable only inside the VPC"
  value       = aws_db_instance.this.endpoint
}

output "images" {
  description = "Deployed images in ECR"
  value       = local.images
}
