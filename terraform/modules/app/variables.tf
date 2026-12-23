variable "name" {
  description = "Name of the app, used to name its resources"
  type        = string
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
}

variable "networking" {
  description = "Where the app runs. Matches the outputs of the networking stack"
  type = object({
    vpc_id                     = string
    public_subnet_ids          = list(string)
    private_subnet_ids         = list(string)
    database_subnet_group_name = string
  })
}

variable "source_dir" {
  description = "Folder holding the web and api source, each with a Dockerfile"
  type        = string
}

variable "listener_port" {
  description = "Port the load balancer listens on"
  type        = number
}

variable "cpu_architecture" {
  description = "CPU type for the images and containers: ARM64 or X86_64"
  type        = string

  validation {
    condition     = contains(["ARM64", "X86_64"], var.cpu_architecture)
    error_message = "The CPU architecture must be ARM64 or X86_64."
  }
}

variable "service_desired_count" {
  description = "Number of containers to run for each service"
  type        = number

  validation {
    condition     = var.service_desired_count >= 1
    error_message = "Each service needs at least one container."
  }
}

variable "service_cpu" {
  description = "CPU units for each container (1024 is one vCPU)"
  type        = number
}

variable "service_memory" {
  description = "Memory for each container, in MiB"
  type        = number
}

variable "log_retention_days" {
  description = "Days to keep container logs"
  type        = number
}

variable "database_engine_version" {
  description = "PostgreSQL version"
  type        = string
}

variable "database_instance_class" {
  description = "RDS instance size"
  type        = string
}

variable "database_allocated_storage" {
  description = "Database storage, in GiB"
  type        = number

  validation {
    condition     = var.database_allocated_storage >= 20
    error_message = "RDS needs at least 20 GiB of gp3 storage."
  }
}
