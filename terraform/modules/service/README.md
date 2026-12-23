# service module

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
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_app_name"></a> [app\_name](#input\_app\_name) | Name of the app the service belongs to. Prefixes the names of its resources | `string` | n/a | yes |
| <a name="input_cluster_arn"></a> [cluster\_arn](#input\_cluster\_arn) | ARN of the ECS cluster to run in | `string` | n/a | yes |
| <a name="input_cpu_architecture"></a> [cpu\_architecture](#input\_cpu\_architecture) | CPU type for the image and containers: ARM64 or X86\_64 | `string` | n/a | yes |
| <a name="input_cpu_units"></a> [cpu\_units](#input\_cpu\_units) | CPU units for each container (1024 is one vCPU) | `number` | n/a | yes |
| <a name="input_desired_count"></a> [desired\_count](#input\_desired\_count) | Number of containers to run | `number` | n/a | yes |
| <a name="input_environment"></a> [environment](#input\_environment) | Environment variables for the container. Never put a secret here | <pre>list(object({<br/>    name  = string<br/>    value = string<br/>  }))</pre> | `[]` | no |
| <a name="input_execution_role_arn"></a> [execution\_role\_arn](#input\_execution\_role\_arn) | ARN of the role ECS uses to pull the image, write logs and read secrets | `string` | n/a | yes |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Days to keep container logs | `number` | n/a | yes |
| <a name="input_memory_mib"></a> [memory\_mib](#input\_memory\_mib) | Memory for each container, in MiB | `number` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the service, such as api | `string` | n/a | yes |
| <a name="input_port"></a> [port](#input\_port) | Port the container listens on. Leave it out if the service accepts no traffic | `number` | `null` | no |
| <a name="input_secrets"></a> [secrets](#input\_secrets) | Environment variables that ECS fills from Secrets Manager. valueFrom is the secret's ARN | <pre>list(object({<br/>    name      = string<br/>    valueFrom = string<br/>  }))</pre> | `[]` | no |
| <a name="input_security_group_description"></a> [security\_group\_description](#input\_security\_group\_description) | Description of the service's security group. Changing it replaces the group | `string` | n/a | yes |
| <a name="input_source_dir"></a> [source\_dir](#input\_source\_dir) | Folder with the service's source code and its Dockerfile | `string` | n/a | yes |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | IDs of the subnets to run the containers in | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource | `map(string)` | `{}` | no |
| <a name="input_target_group_arn"></a> [target\_group\_arn](#input\_target\_group\_arn) | ARN of the load balancer target group to join. Leave it out for no load balancer | `string` | `null` | no |
| <a name="input_task_role_arn"></a> [task\_role\_arn](#input\_task\_role\_arn) | ARN of the role the containers use to call AWS. Leave it out if they don't | `string` | `null` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | ID of the VPC to run in | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_execution_role_arn"></a> [execution\_role\_arn](#output\_execution\_role\_arn) | ARN of the role ECS uses to start the containers |
| <a name="output_image"></a> [image](#output\_image) | Address of the deployed image in ECR |
| <a name="output_log_group_name"></a> [log\_group\_name](#output\_log\_group\_name) | Name of the log group the containers write to |
| <a name="output_repository_url"></a> [repository\_url](#output\_repository\_url) | Address of the ECR repository, without a tag |
| <a name="output_secret_names"></a> [secret\_names](#output\_secret\_names) | Names of the environment variables that ECS fills with secrets |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | ID of the service's security group, for the caller to attach rules to |
| <a name="output_service_name"></a> [service\_name](#output\_service\_name) | Name of the ECS service |
| <a name="output_subnet_ids"></a> [subnet\_ids](#output\_subnet\_ids) | IDs of the subnets the containers run in |
| <a name="output_task_definition_arn"></a> [task\_definition\_arn](#output\_task\_definition\_arn) | ARN of the task definition revision the service runs |
| <a name="output_task_role_arn"></a> [task\_role\_arn](#output\_task\_role\_arn) | ARN of the role the containers use themselves, or null if they have none |
<!-- END_TF_DOCS -->
