variable "environment" {
  description = "Name of the environment, used in tags"
  type        = string
  nullable    = false
}

variable "vpc_cidr_block" {
  description = "IP range of the VPC. Must be a /16"
  type        = string
  nullable    = false
}

variable "availability_zone_count" {
  description = "Number of availability zones to use, from 2 to 4"
  type        = number
  nullable    = false
}
