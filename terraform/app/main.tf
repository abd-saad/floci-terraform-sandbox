data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket                      = "tfstate"
    key                         = "${var.environment}/networking/terraform.tfstate"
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

# floci issues this right away, signed by a certificate authority of its own. Real AWS only
# issues certificates for domains you can prove are yours.
resource "aws_acm_certificate" "this" {
  domain_name       = "localhost"
  validation_method = "DNS"

  tags = {
    Name       = local.name
    AppRole    = "certificate"
    AppPurpose = "HTTPS for the entry point"
  }

  # A certificate in use can't be deleted, so a new one has to take over first.
  lifecycle {
    create_before_destroy = true
  }
}

# Waits until the certificate is issued.
resource "aws_acm_certificate_validation" "this" {
  certificate_arn = aws_acm_certificate.this.arn
}

module "load_balancer" {
  source = "../modules/load-balancer"

  name            = local.name
  vpc_id          = local.networking.vpc_id
  subnet_ids      = local.networking.public_subnet_ids
  https_port      = local.https_port
  http_port       = local.http_port
  certificate_arn = aws_acm_certificate_validation.this.certificate_arn
  services        = local.web_services
  default_service = "web"

  tags = {
    AppRole    = "load-balancer"
    AppPurpose = "Entry point"
  }
}

resource "aws_ecs_cluster" "this" {
  name = local.name

  tags = {
    Name       = local.name
    AppRole    = "cluster"
    AppPurpose = "Runs the containers"
  }
}

module "service" {
  source   = "../modules/service"
  for_each = local.services

  name                       = each.key
  app_name                   = local.name
  security_group_description = each.value.security_group_description

  cluster_arn        = aws_ecs_cluster.this.arn
  execution_role_arn = aws_iam_role.execution[each.key].arn
  task_role_arn      = try(aws_iam_role.task[each.key].arn, null)
  vpc_id             = local.networking.vpc_id
  subnet_ids         = local.networking.private_subnet_ids
  port               = try(each.value.port, null)
  target_group_arn   = lookup(module.load_balancer.target_group_arns, each.key, null)

  source_dir         = "${path.root}/../../src/${each.key}"
  cpu_architecture   = var.cpu_architecture
  cpu_units          = local.service_cpu_units
  memory_mib         = local.service_memory_mib
  desired_count      = var.service_desired_count
  log_retention_days = var.log_retention_days
  environment        = lookup(local.environment, each.key, [])
  secrets            = lookup(local.secrets, each.key, [])

  tags = {
    AppRole    = each.key
    AppPurpose = each.value.purpose
  }

  # The containers need these permissions before they start.
  depends_on = [
    aws_iam_role_policy.database_secret,
    aws_iam_role_policy.attachments,
    aws_iam_role_policy.queue,
    aws_iam_role_policy_attachment.execution,
  ]
}

module "alerts" {
  source = "../modules/alerts"

  name = "${local.name}-alerts"

  tags = {
    AppRole    = "alerts"
    AppPurpose = "Tells people about problems"
  }
}

module "job_queue" {
  source = "../modules/job-queue"

  name                       = "${local.name}-jobs"
  visibility_timeout_seconds = 30
  max_receive_count          = 3
  alarm_topic_arn            = module.alerts.topic_arn

  tags = {
    AppRole    = "job-queue"
    AppPurpose = "Work for the worker"
  }
}

module "attachments" {
  source = "../modules/attachments"

  name            = "${local.name}-attachments"
  allowed_origins = [local.app_url]

  tags = {
    AppRole    = "attachments"
    AppPurpose = "Files that people attach to items"
  }
}

module "database" {
  source = "../modules/database"

  name                  = local.name
  vpc_id                = local.networking.vpc_id
  subnet_group_name     = local.networking.database_subnet_group_name
  engine_version        = "16"
  instance_class        = var.database_instance_class
  allocated_storage_gib = var.database_allocated_storage_gib
  database_name         = "app"
  username              = "app"

  tags = {
    AppRole    = "database"
    AppPurpose = "Stores the items"
  }
}
