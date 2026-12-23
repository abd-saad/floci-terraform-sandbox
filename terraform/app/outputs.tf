output "app_url" {
  description = "Address of the app, through the load balancer"
  value       = "http://localhost:${module.load_balancer.listener_port}"
}

output "database_endpoint" {
  description = "Database address, reachable only inside the VPC"
  value       = module.database.endpoint
}

output "images" {
  description = "Deployed images in ECR"
  value       = { for name, service in module.service : name => service.image }
}
