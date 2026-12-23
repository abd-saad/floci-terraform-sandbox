variable "environment" {
  description = "Name of the environment, used in tags and to find the networking stack's state"
  type        = string
  nullable    = false
}

variable "cpu_architecture" {
  description = "CPU type for the images and containers: ARM64 or X86_64"
  type        = string
  nullable    = false
}

variable "service_desired_count" {
  description = "Number of containers to run for each service"
  type        = number
  nullable    = false
}

variable "log_retention_days" {
  description = "Days to keep container logs"
  type        = number
  default     = 7
  nullable    = false
}

variable "database_instance_class" {
  description = "RDS instance size"
  type        = string
  nullable    = false
}

variable "database_allocated_storage_gib" {
  description = "Database storage, in GiB"
  type        = number
  nullable    = false
}
