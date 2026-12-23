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
