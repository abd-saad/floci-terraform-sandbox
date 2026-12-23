output "address" {
  description = "Hostname of the database, without the port"
  value       = aws_db_instance.this.address
}

output "port" {
  description = "Port the database listens on"
  value       = aws_db_instance.this.port
}

output "endpoint" {
  description = "Hostname and port of the database, as host:port"
  value       = aws_db_instance.this.endpoint
}

output "database_name" {
  description = "Name of the database inside the instance"
  value       = aws_db_instance.this.db_name
}

output "username" {
  description = "Name of the main database user"
  value       = aws_db_instance.this.username
}

output "secret_arn" {
  description = "ARN of the Secrets Manager secret that holds the username and password, as JSON"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "security_group_id" {
  description = "ID of the database's security group, for the caller to add rules to"
  value       = aws_security_group.this.id
}

output "subnet_group_name" {
  description = "Name of the subnet group the database runs in"
  value       = aws_db_instance.this.db_subnet_group_name
}
