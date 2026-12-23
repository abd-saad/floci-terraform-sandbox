# Tests the network design against a mocked AWS. Needs neither floci nor Docker.

mock_provider "aws" {
  # Known IDs, so the tests can tell the route tables apart.
  override_during = plan

  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  override_resource {
    target = module.vpc.aws_route_table.private
    values = { id = "rtb-private" }
  }

  override_resource {
    target = module.vpc.aws_route_table.database
    values = { id = "rtb-database" }
  }
}

variables {
  environment             = "test"
  vpc_cidr_block          = "10.0.0.0/16"
  availability_zone_count = 2
}

run "subnets" {
  command = plan

  assert {
    condition     = length(local.azs) == 2
    error_message = "The VPC should span two availability zones."
  }

  assert {
    condition = alltrue([
      for ids in [output.public_subnet_ids, output.private_subnet_ids, output.database_subnet_ids] :
      length(ids) == 2
    ])
    error_message = "Every tier should have one subnet per availability zone."
  }

  # All subnets are the same size, so distinct ranges can't overlap.
  assert {
    condition = length(distinct(concat(
      module.vpc.public_subnets_cidr_blocks,
      module.vpc.private_subnets_cidr_blocks,
      module.vpc.database_subnets_cidr_blocks,
    ))) == 6
    error_message = "Subnet ranges must not overlap."
  }

  assert {
    condition = alltrue([
      for cidr in concat(
        module.vpc.public_subnets_cidr_blocks,
        module.vpc.private_subnets_cidr_blocks,
        module.vpc.database_subnets_cidr_blocks,
      ) : endswith(cidr, "/24")
    ])
    error_message = "Every subnet should be a /24. The overlap test relies on it."
  }
}

run "routing" {
  command = plan

  assert {
    condition     = length(module.vpc.natgw_ids) == 1
    error_message = "There should be a single, shared NAT gateway."
  }

  # Sharing the private route table would give the database a route through the NAT gateway.
  assert {
    condition     = distinct(module.vpc.database_route_table_ids) == tolist(["rtb-database"])
    error_message = "The database subnets need a route table of their own."
  }

  assert {
    condition = (
      module.vpc.database_internet_gateway_route_id == null &&
      length(module.vpc.database_nat_gateway_route_ids) == 0
    )
    error_message = "The database subnets must have no route to the internet."
  }
}

run "rejects_invalid_values" {
  command = plan

  variables {
    vpc_cidr_block          = "10.0.0.0/24"
    availability_zone_count = 1
  }

  expect_failures = [
    var.vpc_cidr_block,
    var.availability_zone_count,
  ]
}
