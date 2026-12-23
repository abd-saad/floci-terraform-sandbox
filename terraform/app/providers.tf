provider "aws" {
  profile                  = "floci"
  shared_config_files      = ["../_aws/conf"]
  shared_credentials_files = ["../_aws/creds"]

  skip_credentials_validation = true
  skip_metadata_api_check     = true
  s3_use_path_style           = true

  # floci's account. Refuses to run against a real AWS account.
  allowed_account_ids = ["000000000000"]

  # Tags for every resource. Resources add only what is specific to them.
  default_tags {
    tags = {
      Environment = var.environment
      Project     = "floci-sandbox"
      AppId       = "items"
      CostCenter  = "sandbox"
      Terraform   = "true"
    }
  }
}
