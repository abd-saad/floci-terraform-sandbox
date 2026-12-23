data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket                      = "tfstate"
    key                         = "dev/networking/terraform.tfstate"
    region                      = "us-east-1"
    profile                     = "floci"
    shared_config_files         = ["../../../_aws/conf"]
    shared_credentials_files    = ["../../../_aws/creds"]
    endpoints                   = { s3 = "http://localhost:4566" }
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    use_path_style              = true
  }
}

module "app" {
  source = "../../../modules/app"

  name = "app"
  tags = {
    Terraform   = "true"
    Environment = var.environment
  }

  networking    = data.terraform_remote_state.networking.outputs
  source_dir    = "${path.root}/../../../../src"
  listener_port = var.listener_port

  cpu_architecture      = var.cpu_architecture
  service_desired_count = var.service_desired_count
  service_cpu           = var.service_cpu
  service_memory        = var.service_memory
  log_retention_days    = var.log_retention_days

  database_engine_version    = var.database_engine_version
  database_instance_class    = var.database_instance_class
  database_allocated_storage = var.database_allocated_storage
}
