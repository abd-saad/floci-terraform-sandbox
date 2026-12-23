terraform {
  backend "s3" {
    bucket       = "tfstate"
    key          = "networking/terraform.tfstate"
    region       = "us-east-1"
    access_key   = "test"
    secret_key   = "test"
    endpoints = {
      s3 = "http://localhost:4566"
    }
    skip_credentials_validation = true
    skip_region_validation = true
    use_path_style = true
    use_lockfile = true
  }
}