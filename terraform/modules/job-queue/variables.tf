variable "name" {
  description = "Name of the queue, also used to name its dead-letter queue. Changing it replaces both"
  type        = string
  nullable    = false

  # SQS allows 80 characters, and "-dead-letter" takes 12 of them.
  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name)) && length(var.name) <= 68
    error_message = "The name must start with a letter, use only lowercase letters, digits and single hyphens, and have at most 68 characters."
  }
}

variable "visibility_timeout_seconds" {
  description = "Seconds a worker has to finish a job before SQS hands it out again. Make it longer than the slowest job"
  type        = number
  nullable    = false

  validation {
    condition     = var.visibility_timeout_seconds >= 1 && var.visibility_timeout_seconds <= 43200
    error_message = "The visibility timeout must be between 1 and 43200 seconds (12 hours)."
  }
}

variable "max_receive_count" {
  description = "Number of tries a job gets before SQS moves it to the dead-letter queue"
  type        = number
  nullable    = false

  validation {
    condition = (
      var.max_receive_count >= 1 &&
      var.max_receive_count <= 1000 &&
      floor(var.max_receive_count) == var.max_receive_count
    )
    error_message = "The number of tries must be a whole number between 1 and 1000."
  }
}

variable "alarm_topic_arn" {
  description = "ARN of the SNS topic to tell when a job ends up on the dead-letter queue"
  type        = string
  nullable    = false
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
  default     = {}
  nullable    = false
}
