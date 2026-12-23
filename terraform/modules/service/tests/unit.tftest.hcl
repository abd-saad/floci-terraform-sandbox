# Tests the module against a mocked AWS. Needs neither floci nor Docker.
# Keep every run on `command = plan`: applying would build and push the image.

mock_provider "aws" {
  # Known values, so the tests can check what each resource points at.
  override_during = plan

  override_resource {
    target = aws_ecr_repository.this
    values = { repository_url = "registry.test/app/web" }
  }

  override_resource {
    target = aws_security_group.this
    values = { id = "sg-web" }
  }

  override_resource {
    target = aws_cloudwatch_log_group.this
    values = { region = "eu-test-1" }
  }

  override_resource {
    target = aws_ecs_task_definition.this
    values = { arn = "arn:aws:ecs:us-east-1:000000000000:task-definition/app-web:1" }
  }
}

variables {
  name                       = "web"
  app_name                   = "app"
  security_group_description = "Web tier: from the load balancer"
  cluster_arn                = "arn:aws:ecs:us-east-1:000000000000:cluster/app"
  execution_role_arn         = "arn:aws:iam::000000000000:role/app-execution"
  vpc_id                     = "vpc-test"
  subnet_ids                 = ["subnet-private-a", "subnet-private-b"]
  source_dir                 = "../../../src/web"
  port                       = 80
  target_group_arn           = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-web/0000000000000001"
  cpu_units                  = 256
  memory_mib                 = 512
  desired_count              = 1
  log_retention_days         = 7
  cpu_architecture           = "ARM64"
  tags                       = { Team = "test" }
}

run "names" {
  command = plan

  # Changing any of these replaces a live resource.
  assert {
    condition = {
      repository     = aws_ecr_repository.this.name
      log_group      = aws_cloudwatch_log_group.this.name
      security_group = aws_security_group.this.name
      description    = aws_security_group.this.description
      task_family    = aws_ecs_task_definition.this.family
      service        = aws_ecs_service.this.name
      } == {
      repository     = "app/web"
      log_group      = "/ecs/app/web"
      security_group = "app-web"
      description    = "Web tier: from the load balancer"
      task_family    = "app-web"
      service        = "web"
    }
    error_message = "Resource names must follow the app and service names."
  }

  assert {
    condition = (
      aws_security_group.this.tags == tomap({ Team = "test", Name = "app-web" }) &&
      aws_ecs_service.this.tags == tomap({ Team = "test", Name = "app-web" })
    )
    error_message = "Every resource needs the caller's tags and a Name."
  }
}

run "image" {
  command = plan

  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE"
    error_message = "Image tags must be immutable, because a tag identifies its exact source."
  }

  # Written out again on purpose: a different hash would rebuild and redeploy every service.
  assert {
    condition = output.image == "registry.test/app/web:${substr(sha1(join("", [
      for file in sort(fileset("../../../src/web", "**")) :
      "${file}:${filesha1("../../../src/web/${file}")}"
    ])), 0, 12)}"
    error_message = "The image tag must be the first 12 characters of the source hash."
  }

  assert {
    condition     = terraform_data.image.triggers_replace == output.image
    error_message = "A new image address must trigger a new build."
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.this.container_definitions)[0].image == output.image
    error_message = "The container must run the image that was built."
  }
}

run "placement" {
  command = plan

  assert {
    condition = (
      aws_ecs_service.this.network_configuration[0].subnets == toset(["subnet-private-a", "subnet-private-b"]) &&
      aws_ecs_service.this.network_configuration[0].security_groups == toset(["sg-web"]) &&
      aws_ecs_service.this.network_configuration[0].assign_public_ip != true
    )
    error_message = "Containers belong in the given subnets, in their own security group, with no public IP."
  }

  assert {
    condition     = output.subnet_ids == toset(["subnet-private-a", "subnet-private-b"]) && output.security_group_id == "sg-web"
    error_message = "The outputs must show where the containers run."
  }

  assert {
    condition     = aws_ecs_service.this.wait_for_steady_state == true
    error_message = "Apply must wait until the new containers are healthy."
  }

  assert {
    condition     = aws_ecs_service.this.task_definition == output.task_definition_arn
    error_message = "The service must run this module's task definition."
  }
}

run "with_load_balancer" {
  command = plan

  assert {
    condition = (
      one(aws_ecs_service.this.load_balancer).target_group_arn == var.target_group_arn &&
      one(aws_ecs_service.this.load_balancer).container_name == "web" &&
      one(aws_ecs_service.this.load_balancer).container_port == 80
    )
    error_message = "The target group must send traffic to the container's port."
  }

  assert {
    condition = (
      jsonencode(jsondecode(aws_ecs_task_definition.this.container_definitions)[0].portMappings) ==
      jsonencode([{ containerPort = 80, protocol = "tcp" }])
    )
    error_message = "The container must open its port."
  }

  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.this.container_definitions)[0].logConfiguration.options ==
      { awslogs-group = "/ecs/app/web", awslogs-region = "eu-test-1", awslogs-stream-prefix = "ecs" }
    )
    error_message = "Logs must go to the service's log group, in the region of that log group."
  }
}

run "without_port" {
  command = plan

  variables {
    port             = null
    target_group_arn = null
  }

  assert {
    condition     = length(aws_ecs_service.this.load_balancer) == 0
    error_message = "A service without a target group must have no load balancer."
  }

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.this.container_definitions)[0].portMappings) == 0
    error_message = "A service without a port must open no ports."
  }
}

run "environment_and_secrets" {
  command = plan

  variables {
    environment = [{ name = "PGHOST", value = "database.internal" }]
    secrets     = [{ name = "PGPASSWORD", valueFrom = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database:password::" }]
  }

  # As a plain environment variable, a secret would be readable in the task definition.
  assert {
    condition = (
      jsonencode(jsondecode(aws_ecs_task_definition.this.container_definitions)[0].environment) == jsonencode(var.environment) &&
      jsonencode(jsondecode(aws_ecs_task_definition.this.container_definitions)[0].secrets) == jsonencode(var.secrets)
    )
    error_message = "Secrets must reach the container as secrets, not as plain variables."
  }
}

run "rejects_invalid_values" {
  command = plan

  variables {
    subnet_ids       = []
    source_dir       = "../../../src"
    port             = 70000
    cpu_units        = 128
    memory_mib       = 256
    desired_count    = 0
    cpu_architecture = "arm64"
  }

  expect_failures = [
    var.subnet_ids,
    var.source_dir,
    var.port,
    var.cpu_units,
    var.memory_mib,
    var.desired_count,
    var.cpu_architecture,
  ]
}

run "rejects_target_group_without_port" {
  command = plan

  variables {
    port = null
  }

  expect_failures = [var.target_group_arn]
}

run "no_role_by_default" {
  command = plan

  assert {
    condition     = aws_ecs_task_definition.this.task_role_arn == null
    error_message = "Containers must not be able to call AWS unless the caller gives them a role."
  }
}

run "role" {
  command = plan

  variables {
    task_role_arn = "arn:aws:iam::000000000000:role/app-web"
  }

  # The execution role can read secrets, so the containers must never get that one.
  assert {
    condition = (
      aws_ecs_task_definition.this.task_role_arn == "arn:aws:iam::000000000000:role/app-web" &&
      aws_ecs_task_definition.this.execution_role_arn == "arn:aws:iam::000000000000:role/app-execution"
    )
    error_message = "The containers must run with their own role, separate from the one ECS uses."
  }
}
