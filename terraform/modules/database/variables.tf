variable "name" {
  description = "Name of the database instance, also used to name its security group"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name)) && length(var.name) <= 63
    error_message = "The name must start with a letter, use only lowercase letters, digits and single hyphens, and have at most 63 characters."
  }
}

variable "vpc_id" {
  description = "ID of the VPC the database runs in"
  type        = string
  nullable    = false
}

variable "subnet_group_name" {
  description = "Name of the database subnet group, in the same VPC"
  type        = string
  nullable    = false
}

variable "engine_version" {
  description = "PostgreSQL version"
  type        = string
  nullable    = false
}

variable "instance_class" {
  description = "RDS instance size"
  type        = string
  nullable    = false

  validation {
    condition     = startswith(var.instance_class, "db.")
    error_message = "The instance class must start with \"db.\", like db.t4g.micro."
  }
}

variable "allocated_storage_gib" {
  description = "Database storage, in GiB"
  type        = number
  nullable    = false

  validation {
    condition     = var.allocated_storage_gib >= 20
    error_message = "RDS needs at least 20 GiB of gp3 storage."
  }
}

variable "database_name" {
  description = "Name of the database created inside the instance. Changing it replaces the instance"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.database_name))
    error_message = "The database name must start with a letter, use only letters, digits and underscores, and have at most 63 characters."
  }
}

variable "username" {
  description = "Name of the main database user. Changing it replaces the instance"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.username))
    error_message = "The username must start with a letter, use only letters, digits and underscores, and have at most 63 characters."
  }
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
  nullable    = false
}
