variable "state_bucket_name" {
  description = "Name of the S3 bucket for remote state. Each stack's backend.tf must match"
  type        = string
  default     = "tfstate"
}
