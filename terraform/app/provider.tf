terraform {
  required_version = "~> 1.11.4"

  required_providers {
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  profile                  = "floci"
  shared_config_files      = ["../_aws/conf"]
  shared_credentials_files = ["../_aws/creds"]

  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true
}
