# app stack

The app: a web page and an API behind a load balancer, a worker with its job queue, a bucket
for files, and a PostgreSQL database. The [main README](../../README.md#architecture) has a diagram.

The stack connects six modules: [load-balancer](../modules/load-balancer/README.md),
[service](../modules/service/README.md), used once for each service,
[job-queue](../modules/job-queue/README.md), [alerts](../modules/alerts/README.md),
[attachments](../modules/attachments/README.md) and [database](../modules/database/README.md).
It adds what they share:

| File | What it holds |
|---|---|
| `locals.tf` | The list of services, and the settings and secrets each one gets |
| `security.tf` | Who may connect to whom |
| `iam.tf` | The roles ECS uses to start each service, and what the containers themselves may do in AWS |
| `main.tf` | The ECS cluster, the HTTPS certificate, and the calls to the modules |

## Who may connect to whom

```mermaid
flowchart LR
    anyone([Anyone]) -->|8443, and 8080 to redirect| alb[Load balancer]
    alb -->|80| web
    alb -->|8000| api
    api -->|5432| database[(Database)]
    worker -->|5432| database
```

Nothing else may connect to them. The arrows are also the only connections they may open, plus
port 443 from each service to the VPC endpoints and S3. ECS needs that to start them, and `api`
and `worker` use it to reach the job queue. floci doesn't enforce these rules in this setup, so
the tests in `tests/` are what checks them.

## Before you apply

- The [`networking`](../networking/README.md) stack must exist in the same environment.
- Docker must be running, because Terraform builds the images.
- On an Intel machine, set `cpu_architecture` to `X86_64` in `envs/<env>/terraform.tfvars`
  before the first apply. Changing it later doesn't rebuild the images.

## Apply

```sh
mise run apply app
mise run smoke
```

The first apply takes a few minutes. It finishes once the containers are healthy.

## Destroy

> **Warning:** this deletes the database, its data and all attached files. No final snapshot is
> taken.

```sh
mise run destroy app
```

It also deletes the images, the logs, the load balancer and the queues with their jobs. The network stays.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cpu_architecture"></a> [cpu\_architecture](#input\_cpu\_architecture) | CPU type for the images and containers: ARM64 or X86\_64 | `string` | n/a | yes |
| <a name="input_database_allocated_storage_gib"></a> [database\_allocated\_storage\_gib](#input\_database\_allocated\_storage\_gib) | Database storage, in GiB | `number` | n/a | yes |
| <a name="input_database_instance_class"></a> [database\_instance\_class](#input\_database\_instance\_class) | RDS instance size | `string` | n/a | yes |
| <a name="input_environment"></a> [environment](#input\_environment) | Name of the environment, used in tags and to find the networking stack's state | `string` | n/a | yes |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Days to keep container logs | `number` | `7` | no |
| <a name="input_service_desired_count"></a> [service\_desired\_count](#input\_service\_desired\_count) | Number of containers to run for each service | `number` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alerts_queue_url"></a> [alerts\_queue\_url](#output\_alerts\_queue\_url) | Address of the queue that keeps the alerts |
| <a name="output_app_url"></a> [app\_url](#output\_app\_url) | Address of the app, through the load balancer |
| <a name="output_certificate_arn"></a> [certificate\_arn](#output\_certificate\_arn) | ARN of the certificate for HTTPS |
| <a name="output_database_endpoint"></a> [database\_endpoint](#output\_database\_endpoint) | Database address, reachable only inside the VPC |
| <a name="output_dead_letter_alarm_name"></a> [dead\_letter\_alarm\_name](#output\_dead\_letter\_alarm\_name) | Name of the alarm that goes off when a job fails three times |
| <a name="output_dead_letter_queue_url"></a> [dead\_letter\_queue\_url](#output\_dead\_letter\_queue\_url) | Address of the queue for jobs that failed three times |
| <a name="output_http_port"></a> [http\_port](#output\_http\_port) | Port that only redirects to HTTPS |
| <a name="output_images"></a> [images](#output\_images) | Deployed images in ECR |
| <a name="output_queue_url"></a> [queue\_url](#output\_queue\_url) | Address of the job queue, as the containers see it |
<!-- END_TF_DOCS -->
