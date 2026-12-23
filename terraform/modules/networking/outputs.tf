output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets, in zone order"
  value       = [for az in local.azs : aws_subnet.public[az].id]
}

output "private_subnet_ids" {
  description = "IDs of the private subnets, in zone order"
  value       = [for az in local.azs : aws_subnet.private[az].id]
}

output "database_subnet_ids" {
  description = "IDs of the database subnets, in zone order"
  value       = [for az in local.azs : aws_subnet.database[az].id]
}

output "database_subnet_group_name" {
  description = "Name of the RDS subnet group"
  value       = aws_db_subnet_group.database.name
}

output "nat_gateway_id" {
  description = "ID of the NAT gateway that the private subnets share"
  value       = aws_nat_gateway.this.id
}

output "database_route_table_id" {
  description = "ID of the route table of the database subnets, which has no route to the internet"
  value       = aws_route_table.database.id
}

output "endpoint_security_group_id" {
  description = "ID of the security group of the VPC endpoints, for outbound rules"
  value       = aws_security_group.endpoint.id

  # Whoever connects to the endpoints needs them to exist.
  depends_on = [aws_vpc_endpoint.interface]
}

output "s3_prefix_list_id" {
  description = "ID of the list of S3 addresses, for outbound rules"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}
