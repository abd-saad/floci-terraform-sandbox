variable "name" {
  description = "Name of the service, such as api"
  type        = string
  nullable    = false
}

variable "app_name" {
  description = "Name of the app the service belongs to. Prefixes the names of its resources"
  type        = string
  nullable    = false
}

variable "security_group_description" {
  description = "Description of the service's security group. Changing it replaces the group"
  type        = string
  nullable    = false
}

variable "cluster_arn" {
  description = "ARN of the ECS cluster to run in"
  type        = string
  nullable    = false
}

variable "execution_role_arn" {
  description = "ARN of the role ECS uses to pull the image, write logs and read secrets"
  type        = string
  nullable    = false
}

variable "task_role_arn" {
  description = "ARN of the role the containers use to call AWS. Leave it out if they don't"
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "ID of the VPC to run in"
  type        = string
  nullable    = false
}

variable "subnet_ids" {
  description = "IDs of the subnets to run the containers in"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.subnet_ids) > 0
    error_message = "The service needs at least one subnet."
  }
}

variable "source_dir" {
  description = "Folder with the service's source code and its Dockerfile"
  type        = string
  nullable    = false

  validation {
    condition     = fileexists("${var.source_dir}/Dockerfile")
    error_message = "The source folder must contain a Dockerfile."
  }
}

variable "port" {
  description = "Port the container listens on. Leave it out if the service accepts no traffic"
  type        = number
  default     = null

  validation {
    condition     = var.port == null ? true : var.port >= 1 && var.port <= 65535
    error_message = "The port must be between 1 and 65535."
  }
}

variable "target_group_arn" {
  description = "ARN of the load balancer target group to join. Leave it out for no load balancer"
  type        = string
  default     = null

  validation {
    condition     = var.target_group_arn == null || var.port != null
    error_message = "A service with a target group also needs a port."
  }
}

variable "cpu_units" {
  description = "CPU units for each container (1024 is one vCPU)"
  type        = number
  nullable    = false

  validation {
    condition     = var.cpu_units >= 256
    error_message = "Fargate needs at least 256 CPU units."
  }
}

variable "memory_mib" {
  description = "Memory for each container, in MiB"
  type        = number
  nullable    = false

  validation {
    condition     = var.memory_mib >= 512
    error_message = "Fargate needs at least 512 MiB of memory."
  }
}

variable "desired_count" {
  description = "Number of containers to run"
  type        = number
  nullable    = false

  validation {
    condition     = var.desired_count >= 1
    error_message = "The service needs at least one container."
  }
}

variable "log_retention_days" {
  description = "Days to keep container logs"
  type        = number
  nullable    = false
}

variable "cpu_architecture" {
  description = "CPU type for the image and containers: ARM64 or X86_64"
  type        = string
  nullable    = false

  validation {
    condition     = contains(["ARM64", "X86_64"], var.cpu_architecture)
    error_message = "The CPU architecture must be ARM64 or X86_64."
  }
}

variable "environment" {
  description = "Environment variables for the container. Never put a secret here"
  type = list(object({
    name  = string
    value = string
  }))
  default  = []
  nullable = false
}

variable "secrets" {
  description = "Environment variables that ECS fills from Secrets Manager. valueFrom is the secret's ARN"
  type = list(object({
    name      = string
    valueFrom = string
  }))
  default  = []
  nullable = false
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
  nullable    = false
}
