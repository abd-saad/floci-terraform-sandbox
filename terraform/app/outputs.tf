output "app_url" {
  description = "Address of the app, through the load balancer"
  value       = local.app_url
}

output "database_endpoint" {
  description = "Database address, reachable only inside the VPC"
  value       = module.database.endpoint
}

output "images" {
  description = "Deployed images in ECR"
  value       = { for name, service in module.service : name => service.image }
}

output "queue_url" {
  description = "Address of the job queue, as the containers see it"
  value       = module.job_queue.url
}

output "dead_letter_queue_url" {
  description = "Address of the queue for jobs that failed three times"
  value       = module.job_queue.dead_letter_url
}

output "dead_letter_alarm_name" {
  description = "Name of the alarm that goes off when a job fails three times"
  value       = module.job_queue.dead_letter_alarm_name
}

output "alerts_queue_url" {
  description = "Address of the queue that keeps the alerts"
  value       = module.alerts.queue_url
}

output "certificate_arn" {
  description = "ARN of the certificate for HTTPS"
  value       = aws_acm_certificate_validation.this.certificate_arn
}

output "http_port" {
  description = "Port that only redirects to HTTPS"
  value       = module.load_balancer.http_port
}
