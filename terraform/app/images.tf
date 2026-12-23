# Builds src/<name>/Dockerfile and pushes it to ECR. The tag is a hash of the
# source, so any code change produces a new image and a new deployment.
locals {
  image_tags = {
    for name in ["web", "api"] : name => substr(sha1(join("", [
      for file in sort(fileset("${path.module}/src/${name}", "**")) :
      "${file}:${filesha1("${path.module}/src/${name}/${file}")}"
    ])), 0, 12)
  }

  images = {
    for name, tag in local.image_tags :
    name => "${aws_ecr_repository.app[name].repository_url}:${tag}"
  }
}

resource "aws_ecr_repository" "app" {
  for_each = local.image_tags

  name                 = "${local.name}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  tags                 = local.tags

  image_scanning_configuration {
    scan_on_push = true
  }
}

data "aws_ecr_authorization_token" "this" {}

resource "terraform_data" "image" {
  for_each = local.images

  triggers_replace = each.value

  provisioner "local-exec" {
    command = "${path.module}/../../scripts/push-image.sh"

    environment = {
      IMAGE    = each.value
      CONTEXT  = "${path.module}/src/${each.key}"
      USERNAME = data.aws_ecr_authorization_token.this.user_name
      PASSWORD = data.aws_ecr_authorization_token.this.password
    }
  }
}
