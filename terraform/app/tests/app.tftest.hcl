# Tests how the app stack connects its modules, against a mocked AWS. Each module's own
# resources are tested in that module. Keep every run on `command = plan`: applying would
# build and push the images.

mock_provider "aws" {
  # Known IDs, so the tests can check what each rule points at.
  override_during = plan

  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }

  override_resource {
    target = module.load_balancer.aws_security_group.this
    values = { id = "sg-alb" }
  }

  override_resource {
    target = module.service["web"].aws_security_group.this
    values = { id = "sg-web" }
  }

  override_resource {
    target = module.service["api"].aws_security_group.this
    values = { id = "sg-api" }
  }

  override_resource {
    target = module.database.aws_security_group.this
    values = { id = "sg-database" }
  }

  override_resource {
    target = module.load_balancer.aws_lb.this
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:loadbalancer/app/app/0000000000000003" }
  }

  override_resource {
    target = module.load_balancer.aws_lb_listener.http
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:listener/app/app/0000000000000003/0000000000000004" }
  }

  override_resource {
    target = module.load_balancer.aws_lb_target_group.service["web"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-web/0000000000000001" }
  }

  override_resource {
    target = module.load_balancer.aws_lb_target_group.service["api"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-api/0000000000000002" }
  }

  override_resource {
    target = aws_iam_role.execution
    values = { arn = "arn:aws:iam::000000000000:role/app-execution" }
  }

  override_resource {
    target = aws_ecs_cluster.this
    values = { arn = "arn:aws:ecs:us-east-1:000000000000:cluster/app" }
  }

  override_resource {
    target = module.database.aws_db_instance.this
    values = {
      address = "database.internal"
      master_user_secret = [{
        secret_arn = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database"
      }]
    }
  }
}

# Mocking AWS doesn't cover remote state. Without this, the tests would read it from floci.
override_data {
  target = data.terraform_remote_state.networking
  values = {
    outputs = {
      vpc_id                     = "vpc-test"
      public_subnet_ids          = ["subnet-public-a", "subnet-public-b"]
      private_subnet_ids         = ["subnet-private-a", "subnet-private-b"]
      database_subnet_ids        = ["subnet-database-a", "subnet-database-b"]
      database_subnet_group_name = "database"
      endpoint_security_group_id = "sg-endpoint"
      s3_prefix_list_id          = "pl-s3"
    }
  }
}

variables {
  environment                    = "test"
  cpu_architecture               = "ARM64"
  service_desired_count          = 1
  database_instance_class        = "db.t4g.micro"
  database_allocated_storage_gib = 20
}

run "network_rules" {
  command = plan

  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.public.security_group_id == "sg-alb" &&
      aws_vpc_security_group_ingress_rule.public.from_port == 8080 &&
      aws_vpc_security_group_ingress_rule.public.to_port == 8080
    )
    error_message = "Public access must reach only the load balancer, on port 8080."
  }

  # Each entry reads: tier = who may connect, and on which port.
  assert {
    condition = {
      for tier, rule in aws_vpc_security_group_ingress_rule.tier :
      tier => "${rule.security_group_id} from ${coalesce(rule.referenced_security_group_id, "nobody")} on ${rule.from_port}-${rule.to_port}"
      } == {
      web      = "sg-web from sg-alb on 80-80"
      api      = "sg-api from sg-alb on 8000-8000"
      database = "sg-database from sg-api on 5432-5432"
    }
    error_message = "Each tier must accept traffic only from the tier before it, on its own port."
  }

  assert {
    condition = alltrue([
      for rule in aws_vpc_security_group_ingress_rule.tier :
      rule.cidr_ipv4 == null && rule.cidr_ipv6 == null
    ])
    error_message = "Only the load balancer may accept traffic from an IP range."
  }

  # Everything each tier may connect to. A tier that isn't listed may not connect anywhere.
  assert {
    condition = toset([
      for rule in concat(
        values(aws_vpc_security_group_egress_rule.tier),
        values(aws_vpc_security_group_egress_rule.endpoint),
        values(aws_vpc_security_group_egress_rule.s3),
      ) :
      "${rule.security_group_id} to ${coalesce(rule.referenced_security_group_id, rule.prefix_list_id, "anywhere")} on ${rule.from_port}-${rule.to_port}"
      ]) == toset([
      "sg-alb to sg-web on 80-80",
      "sg-alb to sg-api on 8000-8000",
      "sg-api to sg-database on 5432-5432",
      "sg-web to sg-endpoint on 443-443",
      "sg-api to sg-endpoint on 443-443",
      "sg-web to pl-s3 on 443-443",
      "sg-api to pl-s3 on 443-443",
    ])
    error_message = "Each tier may connect only to what it needs, and the database to nothing."
  }

  assert {
    condition = alltrue([
      for rule in concat(
        values(aws_vpc_security_group_egress_rule.tier),
        values(aws_vpc_security_group_egress_rule.endpoint),
        values(aws_vpc_security_group_egress_rule.s3),
      ) : rule.cidr_ipv4 == null && rule.cidr_ipv6 == null && rule.ip_protocol == "tcp"
    ])
    error_message = "No tier may connect to an IP range."
  }
}

run "placement" {
  command = plan

  assert {
    condition     = toset(module.load_balancer.subnet_ids) == toset(["subnet-public-a", "subnet-public-b"])
    error_message = "The load balancer belongs in the public subnets."
  }

  assert {
    condition = alltrue([
      for service in module.service :
      toset(service.subnet_ids) == toset(["subnet-private-a", "subnet-private-b"])
    ])
    error_message = "Containers belong in the private subnets."
  }

  assert {
    condition     = module.database.subnet_group_name == "database"
    error_message = "The database belongs in the database subnets."
  }
}

run "database_password" {
  command = plan

  # As a plain environment variable, the password would be readable in the task definition.
  assert {
    condition = (
      contains([for secret in local.secrets.api : secret.name], "PGPASSWORD") &&
      !contains([for variable in local.environment.api : variable.name], "PGPASSWORD")
    )
    error_message = "The API must get the password as a secret, not as a plain variable."
  }

  assert {
    condition     = join(",", keys(local.secrets)) == "api"
    error_message = "Only the API may read the database password."
  }
}

run "routing" {
  command = plan

  assert {
    condition     = toset(local.services.api.path_patterns) == toset(["/items", "/items/*"])
    error_message = "Only /items and /items/* should go to the API."
  }
}
