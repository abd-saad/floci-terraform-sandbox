# Service

Runs one application service as containers on ECS Fargate. Call it once per service.

It creates:

- an ECR repository, and an image built from the service's source folder
- a log group
- a security group without any rules
- an ECS task definition and service

The image tag is a hash of the source folder, so changed code gives a new image and a new
deployment. Apply waits until the new containers are healthy.

## What it expects from the caller

- An ECS cluster, a VPC with subnets, and an execution role that can pull images, write logs
  and read the secrets you pass in.
- All security group rules. Without an outbound rule, the containers can't reach anything.
- `depends_on` for whatever must exist before the containers start, such as the execution
  role's policies and the load balancer's listener and rules.
- Docker, on the machine that runs Terraform.

A service without a `port` accepts no traffic. To put a service behind a load balancer, set
both `port` and `target_group_arn`.

## Usage

```hcl
module "web" {
  source = "../modules/service"

  name                       = "web"
  app_name                   = "app"
  security_group_description = "Web tier: from the load balancer"
  source_dir                 = "../../src/web"

  cluster_arn        = aws_ecs_cluster.this.arn
  execution_role_arn = aws_iam_role.execution.arn
  vpc_id             = var.vpc_id
  subnet_ids         = var.private_subnet_ids

  port             = 80
  target_group_arn = aws_lb_target_group.web.arn

  cpu_architecture   = "ARM64"
  cpu_units          = 256
  memory_mib         = 512
  desired_count      = 1
  log_retention_days = 7

  depends_on = [
    aws_iam_role_policy_attachment.execution,
    aws_lb_listener.http,
  ]
}
```

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
