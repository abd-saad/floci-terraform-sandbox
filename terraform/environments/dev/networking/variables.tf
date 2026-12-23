variable "environment" {
  description = "Name of the environment, used in tags"
  type        = string
}

variable "vpc_cidr_block" {
  description = "IP range of the VPC. Must be a /16, because each subnet is a /24 within it"
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr_block, 0)) && endswith(var.vpc_cidr_block, "/16")
    error_message = "The VPC range must be a valid /16, such as 10.0.0.0/16."
  }
}

variable "availability_zone_count" {
  description = "Number of availability zones to use, each with one subnet per tier"
  type        = number

  # Subnet numbering leaves room for four per tier. Load balancers and RDS need two.
  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 4
    error_message = "Use between 2 and 4 availability zones."
  }
}
