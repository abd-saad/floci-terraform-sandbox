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
  name          = "app"
  networking    = data.terraform_remote_state.networking.outputs
  listener_port = 8080

  database_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn

  services = {
    web = {
      port        = 80
      health_path = "/"
      environment = []
      secrets     = []
    }

    api = {
      port        = 8000
      health_path = "/health"
      environment = [
        { name = "PGHOST", value = aws_db_instance.this.address },
        { name = "PGPORT", value = tostring(aws_db_instance.this.port) },
        { name = "PGDATABASE", value = aws_db_instance.this.db_name },
        { name = "PGUSER", value = aws_db_instance.this.username },
      ]
      secrets = [
        { name = "PGPASSWORD", valueFrom = "${local.database_secret_arn}:password::" },
      ]
    }
  }

  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}
