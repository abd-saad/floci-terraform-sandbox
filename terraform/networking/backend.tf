# The state key depends on the environment, so the mise tasks pass it:
# <env>/networking/terraform.tfstate
terraform {
  backend "s3" {
    bucket       = "tfstate"
    region       = "us-east-1"
    use_lockfile = true

    profile                  = "floci"
    shared_config_files      = ["../_aws/conf"]
    shared_credentials_files = ["../_aws/creds"]

    endpoints = {
      s3 = "http://localhost:4566"
    }

    # Without these the backend calls the real AWS STS and fails with a 403.
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    use_path_style              = true
  }
}
