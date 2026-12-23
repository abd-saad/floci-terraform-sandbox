# Builds <source_dir>/Dockerfile and pushes it to ECR. The tag is a hash of the
# source, so any code change produces a new image and a new deployment.
locals {
  image_tag = substr(sha1(join("", [
    for file in sort(fileset(var.source_dir, "**")) :
    "${file}:${filesha1("${var.source_dir}/${file}")}"
  ])), 0, 12)

  image = "${aws_ecr_repository.this.repository_url}:${local.image_tag}"

  image_platforms = {
    ARM64  = "linux/arm64"
    X86_64 = "linux/amd64"
  }
}

resource "aws_ecr_repository" "this" {
  name                 = "${var.app_name}/${var.name}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  tags                 = merge(var.tags, { Name = "${var.app_name}/${var.name}" })

  image_scanning_configuration {
    scan_on_push = true
  }
}

# This login ends up in the state. An ephemeral resource would avoid that, but Terraform's
# tests can't mock those yet.
data "aws_ecr_authorization_token" "this" {}

resource "terraform_data" "image" {
  triggers_replace = local.image

  provisioner "local-exec" {
    command = "${path.module}/scripts/push-image.sh"

    environment = {
      IMAGE    = local.image
      CONTEXT  = var.source_dir
      PLATFORM = local.image_platforms[var.cpu_architecture]
      USERNAME = data.aws_ecr_authorization_token.this.user_name
      PASSWORD = data.aws_ecr_authorization_token.this.password
    }
  }
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${var.app_name}/${var.name}"
  retention_in_days = var.log_retention_days
  tags              = merge(var.tags, { Name = "/ecs/${var.app_name}/${var.name}" })
}

# Has no rules of its own. The calling stack decides who may connect to whom.
resource "aws_security_group" "this" {
  name        = "${var.app_name}-${var.name}"
  description = var.security_group_description
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.app_name}-${var.name}" })
}

resource "aws_ecs_task_definition" "this" {
  family                   = "${var.app_name}-${var.name}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu_units
  memory                   = var.memory_mib
  execution_role_arn       = var.execution_role_arn
  task_role_arn            = var.task_role_arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = var.cpu_architecture
  }

  container_definitions = jsonencode([{
    name         = var.name
    image        = local.image
    essential    = true
    portMappings = [for port in var.port[*] : { containerPort = port, protocol = "tcp" }]
    environment  = var.environment
    secrets      = var.secrets

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group = aws_cloudwatch_log_group.this.name
        # Not from the aws_region data source: the caller sets depends_on on this module,
        # which can delay data sources until apply. The region would then be unknown in
        # the plan, and the service would be redeployed for no reason.
        awslogs-region        = aws_cloudwatch_log_group.this.region
        awslogs-stream-prefix = "ecs"
      }
    }
  }])

  tags = merge(var.tags, { Name = "${var.app_name}-${var.name}" })

  depends_on = [terraform_data.image]
}

resource "aws_ecs_service" "this" {
  name            = var.name
  cluster         = var.cluster_arn
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  # Apply only finishes once the new tasks are healthy.
  wait_for_steady_state = true

  network_configuration {
    subnets         = var.subnet_ids
    security_groups = [aws_security_group.this.id]
  }

  dynamic "load_balancer" {
    for_each = var.target_group_arn == null ? [] : [var.target_group_arn]

    content {
      target_group_arn = load_balancer.value
      container_name   = var.name
      container_port   = var.port
    }
  }

  tags = merge(var.tags, { Name = "${var.app_name}-${var.name}" })
}
