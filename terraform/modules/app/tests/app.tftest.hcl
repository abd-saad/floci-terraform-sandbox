# Tests the app's design rules against a mocked AWS. Needs neither floci nor Docker.
# Keep every run on `command = plan`: applying would build and push the images.

mock_provider "aws" {
  # Known IDs, so the tests can check what each rule points at.
  override_during = plan

  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }

  override_resource {
    target = aws_security_group.tier["alb"]
    values = { id = "sg-alb" }
  }

  override_resource {
    target = aws_security_group.tier["web"]
    values = { id = "sg-web" }
  }

  override_resource {
    target = aws_security_group.tier["api"]
    values = { id = "sg-api" }
  }

  override_resource {
    target = aws_security_group.tier["database"]
    values = { id = "sg-database" }
  }

  override_resource {
    target = aws_lb_target_group.service["web"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-web/0000000000000001" }
  }

  override_resource {
    target = aws_lb_target_group.service["api"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-api/0000000000000002" }
  }

  override_resource {
    target = aws_lb.this
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:loadbalancer/app/app/0000000000000003" }
  }

  override_resource {
    target = aws_lb_listener.http
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:listener/app/app/0000000000000003/0000000000000004" }
  }

  override_resource {
    target = aws_iam_role.execution
    values = { arn = "arn:aws:iam::000000000000:role/app-execution" }
  }

  override_resource {
    target = aws_db_instance.this
    values = {
      address = "database.internal"
      master_user_secret = [{
        secret_arn = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database"
      }]
    }
  }
}

variables {
  name       = "app"
  source_dir = "../../../src"

  networking = {
    vpc_id                     = "vpc-test"
    public_subnet_ids          = ["subnet-public-a", "subnet-public-b"]
    private_subnet_ids         = ["subnet-private-a", "subnet-private-b"]
    database_subnet_group_name = "database"
  }

  listener_port              = 8080
  cpu_architecture           = "ARM64"
  service_desired_count      = 1
  service_cpu                = 256
  service_memory             = 512
  log_retention_days         = 7
  database_engine_version    = "16"
  database_instance_class    = "db.t4g.micro"
  database_allocated_storage = 20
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

  assert {
    condition = !contains(
      [for rule in aws_vpc_security_group_egress_rule.all : rule.security_group_id], "sg-database"
    )
    error_message = "The database must have no outbound rule."
  }
}

run "placement" {
  command = plan

  assert {
    condition     = aws_lb.this.subnets == toset(["subnet-public-a", "subnet-public-b"])
    error_message = "The load balancer belongs in the public subnets."
  }

  assert {
    condition = alltrue([
      for name, service in aws_ecs_service.service :
      service.network_configuration[0].subnets == toset(["subnet-private-a", "subnet-private-b"]) &&
      service.network_configuration[0].security_groups == toset(["sg-${name}"]) &&
      service.network_configuration[0].assign_public_ip != true
    ])
    error_message = "Containers belong in the private subnets, in their own tier, with no public IP."
  }
}

run "database" {
  command = plan

  assert {
    condition     = aws_db_instance.this.publicly_accessible == false
    error_message = "The database must not be public."
  }

  assert {
    condition     = aws_db_instance.this.db_subnet_group_name == "database"
    error_message = "The database belongs in the database subnets."
  }

  assert {
    condition     = aws_db_instance.this.vpc_security_group_ids == toset(["sg-database"])
    error_message = "The database must use only its own security group."
  }

  assert {
    condition     = aws_db_instance.this.storage_encrypted == true
    error_message = "Database storage must be encrypted."
  }

  assert {
    condition     = aws_db_instance.this.manage_master_user_password == true
    error_message = "AWS must manage the password, so it never appears in the code or state."
  }

  # As a plain environment variable, the password would be readable in the task definition.
  assert {
    condition = (
      contains([for secret in local.services.api.secrets : secret.name], "PGPASSWORD") &&
      !contains([for variable in local.services.api.environment : variable.name], "PGPASSWORD")
    )
    error_message = "The API must get the password as a secret, not as a plain variable."
  }
}

run "routing" {
  command = plan

  assert {
    condition = toset(flatten([
      for condition in aws_lb_listener_rule.api.condition : [
        for pattern in condition.path_pattern : tolist(pattern.values)
      ]
    ])) == toset(["/items", "/items/*"])
    error_message = "Only /items and /items/* should match the API rule."
  }

  assert {
    condition     = endswith(aws_lb_listener_rule.api.action[0].target_group_arn, "targetgroup/app-api/0000000000000002")
    error_message = "The /items paths must go to the API."
  }

  assert {
    condition     = endswith(aws_lb_listener.http.default_action[0].target_group_arn, "targetgroup/app-web/0000000000000001")
    error_message = "Everything else must go to the web page."
  }
}

run "images" {
  command = plan

  assert {
    condition = alltrue([
      for repository in aws_ecr_repository.app : repository.image_tag_mutability == "IMMUTABLE"
    ])
    error_message = "Image tags must be immutable, because a tag identifies its exact source."
  }
}

run "rejects_invalid_values" {
  command = plan

  variables {
    cpu_architecture           = "arm64"
    service_desired_count      = 0
    database_allocated_storage = 5
  }

  expect_failures = [
    var.cpu_architecture,
    var.service_desired_count,
    var.database_allocated_storage,
  ]
}
