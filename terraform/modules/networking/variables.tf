variable "name" {
  description = "Name of the VPC and the database subnet group, and the prefix of every other name"
  type        = string
  nullable    = false

  # RDS accepts only lowercase subnet group names, and reports a bad one during the apply.
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.name)) && var.name != "default"
    error_message = "Use lowercase letters, digits and hyphens, starting with a letter. RDS reserves the name \"default\"."
  }
}

variable "vpc_cidr_block" {
  description = "IP range of the VPC. Must be a /16, because each subnet is a /24 within it"
  type        = string
  nullable    = false

  validation {
    condition     = can(cidrhost(var.vpc_cidr_block, 0)) && endswith(var.vpc_cidr_block, "/16")
    error_message = "The VPC range must be a valid /16, such as 10.0.0.0/16."
  }
}

variable "availability_zone_count" {
  description = "Number of availability zones to use, each with one subnet per tier"
  type        = number
  nullable    = false

  # Subnet numbering leaves room for four per tier. Load balancers and RDS need two.
  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 4
    error_message = "Use between 2 and 4 availability zones."
  }
}

variable "interface_endpoints" {
  description = "AWS services to reach privately, such as logs or ecr.api. S3 is always included"
  type        = set(string)
  nullable    = false
}

variable "tags" {
  description = "Tags for every resource that supports them, next to its own Name tag"
  type        = map(string)
  default     = {}
  nullable    = false
}
