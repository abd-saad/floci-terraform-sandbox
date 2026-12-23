# Builds <source_dir>/<name>/Dockerfile and pushes it to ECR. The tag is a hash of the
# source, so any code change produces a new image and a new deployment.
locals {
  image_tags = {
    for name in ["web", "api"] : name => substr(sha1(join("", [
      for file in sort(fileset("${var.source_dir}/${name}", "**")) :
      "${file}:${filesha1("${var.source_dir}/${name}/${file}")}"
    ])), 0, 12)
  }

  image_platforms = {
    ARM64  = "linux/arm64"
    X86_64 = "linux/amd64"
  }

  images = {
    for name, tag in local.image_tags :
    name => "${aws_ecr_repository.app[name].repository_url}:${tag}"
  }
}

resource "aws_ecr_repository" "app" {
  for_each = local.image_tags

  name                 = "${var.name}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  tags                 = var.tags

  image_scanning_configuration {
    scan_on_push = true
  }
}

data "aws_ecr_authorization_token" "this" {}

resource "terraform_data" "image" {
  for_each = local.images

  triggers_replace = each.value

  provisioner "local-exec" {
    command = "${path.module}/scripts/push-image.sh"

    environment = {
      IMAGE    = each.value
      CONTEXT  = "${var.source_dir}/${each.key}"
      PLATFORM = local.image_platforms[var.cpu_architecture]
      USERNAME = data.aws_ecr_authorization_token.this.user_name
      PASSWORD = data.aws_ecr_authorization_token.this.password
    }
  }
}
