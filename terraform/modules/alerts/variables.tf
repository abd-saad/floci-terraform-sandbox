variable "name" {
  description = "Name of the topic and its queue. Changing it replaces both"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name)) && length(var.name) <= 80
    error_message = "The name must start with a letter, use only lowercase letters, digits and single hyphens, and have at most 80 characters."
  }
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
  nullable    = false
}
