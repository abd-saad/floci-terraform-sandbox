output "app_url" {
  description = "Address of the app, through the load balancer"
  value       = module.app.app_url
}

output "database_endpoint" {
  description = "Database address, reachable only inside the VPC"
  value       = module.app.database_endpoint
}

output "images" {
  description = "Deployed images in ECR"
  value       = module.app.images
}
