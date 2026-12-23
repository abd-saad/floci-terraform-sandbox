data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "database_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [module.database.secret_arn]
  }
}

# Used by ECS itself to start each service's containers: pull the image, write logs and read
# secrets. One role per service, so ECS can't hand a service secrets that it has no use for.
resource "aws_iam_role" "execution" {
  for_each = local.services

  name               = "${local.name}-${each.key}-execution"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = {
    Name       = "${local.name}-${each.key}-execution"
    AppRole    = "execution-role"
    AppPurpose = "Lets ECS start the ${each.key} containers"
  }
}

resource "aws_iam_role_policy_attachment" "execution" {
  for_each = local.services

  role       = aws_iam_role.execution[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "database_secret" {
  for_each = local.secrets

  name   = "database-secret"
  role   = aws_iam_role.execution[each.key].id
  policy = data.aws_iam_policy_document.database_secret.json
}

# What each container may do itself.
locals {
  # Services whose code calls AWS. The others get no role.
  task_roles = toset(["api", "worker"])

  queue_actions = {
    api    = ["sqs:SendMessage"]
    worker = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:ChangeMessageVisibility"]
  }
}

data "aws_iam_policy_document" "queue" {
  for_each = local.queue_actions

  statement {
    actions   = each.value
    resources = [module.job_queue.arn]
  }
}

resource "aws_iam_role" "task" {
  for_each = local.task_roles

  name               = "${local.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = {
    Name       = "${local.name}-${each.key}"
    AppRole    = each.key
    AppPurpose = "What the ${each.key} containers may do in AWS"
  }
}

resource "aws_iam_role_policy" "queue" {
  for_each = local.queue_actions

  name   = "queue"
  role   = aws_iam_role.task[each.key].id
  policy = data.aws_iam_policy_document.queue[each.key].json
}

# The links it signs work only for what the API itself may do.
data "aws_iam_policy_document" "attachments" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${module.attachments.arn}/*"]
  }
}

resource "aws_iam_role_policy" "attachments" {
  name   = "attachments"
  role   = aws_iam_role.task["api"].id
  policy = data.aws_iam_policy_document.attachments.json
}
