provider "aws" {
  profile                  = "floci"
  shared_config_files      = ["../../../_aws/conf"]
  shared_credentials_files = ["../../../_aws/creds"]

  skip_credentials_validation = true
  skip_metadata_api_check     = true
  s3_use_path_style           = true
}
