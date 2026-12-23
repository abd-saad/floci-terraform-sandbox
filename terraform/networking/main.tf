module "networking" {
  source = "../modules/networking"

  name                    = "main"
  vpc_cidr_block          = var.vpc_cidr_block
  availability_zone_count = var.availability_zone_count

  tags = {
    AppRole    = "network"
    AppPurpose = "Network for the app"
  }
}
