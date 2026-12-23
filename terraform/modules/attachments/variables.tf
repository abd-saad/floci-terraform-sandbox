variable "name" {
  description = "Name of the bucket. On real AWS, no other account may use the same name. Changing it replaces the bucket"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name)) && length(var.name) >= 3 && length(var.name) <= 63
    error_message = "The name must start with a letter, use only lowercase letters, digits and single hyphens, and have 3 to 63 characters."
  }
}

variable "allowed_origins" {
  description = "Origins whose web pages may upload and download files, such as https://app.example.com or http://localhost:8080"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.allowed_origins) > 0
    error_message = "At least one origin is needed."
  }

  # S3 compares origins as text, so "https://app.example.com/" would never match.
  validation {
    condition = alltrue([
      for origin in var.allowed_origins : can(regex("^https?://[a-z0-9.-]+(:[0-9]+)?$", origin))
    ])
    error_message = "Each origin must look like http(s)://host or http(s)://host:port, in lowercase, with no path and no \"*\"."
  }
}

variable "tags" {
  description = "Tags for the bucket"
  type        = map(string)
  default     = {}
  nullable    = false
}
