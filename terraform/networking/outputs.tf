output "vpc_id" {
  description = "ID of the VPC"
  value       = module.networking.vpc_id
}

output "vpc_cidr_block" {
  description = "IP range of the VPC"
  value       = module.networking.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.networking.private_subnet_ids
}

output "database_subnet_ids" {
  description = "IDs of the database subnets"
  value       = module.networking.database_subnet_ids
}

output "database_subnet_group_name" {
  description = "Name of the RDS subnet group"
  value       = module.networking.database_subnet_group_name
}

output "endpoint_security_group_id" {
  description = "ID of the security group of the VPC endpoints, for outbound rules"
  value       = module.networking.endpoint_security_group_id
}

output "s3_prefix_list_id" {
  description = "ID of the list of S3 addresses, for outbound rules"
  value       = module.networking.s3_prefix_list_id
}
