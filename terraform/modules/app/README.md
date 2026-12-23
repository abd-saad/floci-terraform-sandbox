# app module

A three-tier app: a load balancer, `web` and `api` services on ECS Fargate, and PostgreSQL
on RDS. It builds both images and pushes them to ECR, so it needs Docker.

It holds no environment settings. `terraform/environments/dev/app` shows how to call it.

| File | What it holds |
|---|---|
| `main.tf` | What each service runs: port, health check, settings and secrets |
| `alb.tf` | Load balancer and routing |
| `ecs.tf` | Cluster, services, logs and permissions |
| `database.tf` | PostgreSQL |
| `images.tf` | Image repositories and builds |
| `security.tf` | Who may connect to what |

Inputs are described in `variables.tf` and outputs in `outputs.tf`.

- `source_dir` must contain `web/` and `api/`, each with a Dockerfile.
- Choose `cpu_architecture` before the first apply. Image tags don't include it, so changing
  it later wouldn't rebuild the images.
- Destroying the module deletes the database and its data.
