variable "name" {
  description = "Name of the load balancer, also used to name its security group and target groups"
  type        = string
  nullable    = false
}

variable "vpc_id" {
  description = "ID of the VPC the load balancer and its services run in"
  type        = string
  nullable    = false
}

variable "subnet_ids" {
  description = "IDs of the subnets for the load balancer, in at least two availability zones"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "The load balancer needs at least two subnets."
  }
}

variable "https_port" {
  description = "Port that serves the app"
  type        = number
  nullable    = false
}

variable "http_port" {
  description = "Port that only redirects to the HTTPS port"
  type        = number
  nullable    = false

  validation {
    condition     = var.http_port != var.https_port
    error_message = "HTTP and HTTPS need different ports."
  }
}

variable "certificate_arn" {
  description = "ARN of the certificate for HTTPS. It must be issued already"
  type        = string
  nullable    = false
}

variable "services" {
  description = <<-EOT
    Services behind the load balancer, by name. `port` and `health_path` belong to the
    containers. Requests that match `path_patterns` go to that service, and the lowest
    `priority` is checked first.
  EOT
  type = map(object({
    port          = number
    health_path   = string
    path_patterns = optional(list(string), [])
    priority      = optional(number)
  }))
  nullable = false

  validation {
    condition = alltrue([
      for service in var.services : length(service.path_patterns) == 0 || service.priority != null
    ])
    error_message = "A service with path_patterns also needs a priority."
  }

  validation {
    condition = length(distinct([
      for service in var.services : service.priority if service.priority != null
      ])) == length([
      for service in var.services : service.priority if service.priority != null
    ])
    error_message = "Each service needs its own priority."
  }
}

variable "default_service" {
  description = "Name of the service that gets every request no path pattern matches"
  type        = string
  nullable    = false

  validation {
    condition     = contains(keys(var.services), var.default_service)
    error_message = "The default service must be one of the services."
  }
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
  nullable    = false
}
