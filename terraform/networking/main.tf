module "networking" {
  source = "../modules/networking"

  name                    = "main"
  vpc_cidr_block          = var.vpc_cidr_block
  availability_zone_count = var.availability_zone_count

  # What ECS needs to start the containers, and SQS for the app itself.
  interface_endpoints = ["ecr.api", "ecr.dkr", "logs", "secretsmanager", "sqs"]

  tags = {
    AppRole    = "network"
    AppPurpose = "Network for the app"
  }
}
