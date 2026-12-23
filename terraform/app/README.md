# app stack

The three-tier app: a web page, an API and a PostgreSQL database behind a load balancer. The
[main README](../../README.md#architecture) has a diagram.

The stack connects three modules: [load-balancer](../modules/load-balancer/README.md),
[service](../modules/service/README.md), used once for each service, and
[database](../modules/database/README.md). It adds what they share:

| File | What it holds |
|---|---|
| `locals.tf` | The list of services, and the settings and secrets each one gets |
| `security.tf` | Who may connect to whom |
| `iam.tf` | The role ECS uses to pull images, write logs and read the database password |
| `main.tf` | The ECS cluster, and the calls to the modules |

## Who may connect to whom

```mermaid
flowchart LR
    anyone([Anyone]) -->|8080| alb[Load balancer]
    alb -->|80| web
    alb -->|8000| api
    api -->|5432| database[(Database)]
```

Nothing else may connect to them. The arrows are also the only connections they may open, plus
port 443 from `web` and `api` to the VPC endpoints and S3, which ECS needs to start them. floci doesn't enforce these rules in this setup, so the tests in
`tests/` are what checks them.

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

> **Warning:** this deletes the database and its data. No final snapshot is taken.

```sh
mise run destroy app
```

It also deletes the images, the logs and the load balancer. The network stays.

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
| <a name="output_app_url"></a> [app\_url](#output\_app\_url) | Address of the app, through the load balancer |
| <a name="output_database_endpoint"></a> [database\_endpoint](#output\_database\_endpoint) | Database address, reachable only inside the VPC |
| <a name="output_images"></a> [images](#output\_images) | Deployed images in ECR |
<!-- END_TF_DOCS -->
