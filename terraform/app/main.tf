data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket                      = "tfstate"
    key                         = "networking/terraform.tfstate"
    region                      = "us-east-1"
    profile                     = "floci"
    shared_config_files         = ["../_aws/conf"]
    shared_credentials_files    = ["../_aws/creds"]
    endpoints                   = { s3 = "http://localhost:4566" }
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    use_path_style              = true
  }
}

locals {
  name       = "app"
  networking = data.terraform_remote_state.networking.outputs

  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}
