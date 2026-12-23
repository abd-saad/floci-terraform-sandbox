# floci sandbox

A three-tier web app on AWS, built with Terraform and run entirely on your own machine
against [floci](https://floci.io/floci/), a local AWS emulator. Nothing here touches a real
AWS account.

- **Infrastructure:** VPC, load balancer, ECS Fargate and PostgreSQL on RDS, in separate
  stacks with remote state.
- **Tests:** the network and security design is tested in seconds against a mocked AWS, and
  the running app is tested end to end.
- **CI:** every pull request is linted, scanned, and built from nothing in floci.

## Quick start

Needs Docker, `jq` and [mise](https://mise.jdx.dev), which installs Terraform and the
other tools.

```sh
mise trust && mise install
mise run up                 # start floci on localhost:4566
mise run bootstrap          # create the state bucket
mise run apply networking   # create the VPC
mise run apply app          # build the images, create the app (a few minutes)
mise run smoke              # test it
```

App: <http://localhost:8080>

Web console: open <http://localhost:4566/_floci/ui>. It starts on first visit.

## Layout

| Path | What it does |
|---|---|
| `compose.yaml` | Runs floci, with data saved in `./data` |
| `mise.toml` | Tool versions and tasks |
| `terraform/_aws/` | `floci` AWS profile. The `test`/`test` credentials are dummies |
| `terraform/bootstrap/` | S3 bucket for remote state. Keeps its own state locally |
| `terraform/environments/dev/` | The `dev` environment: one folder per stack, with its settings in `terraform.tfvars` |
| `terraform/environments/dev/networking/` | VPC, public and private and database subnets in two AZs, one NAT gateway |
| `terraform/environments/dev/app/` | Calls the `app` module. Needs `networking` |
| `terraform/modules/app/` | Three-tier app: load balancer, ECS services and PostgreSQL. [Details](terraform/modules/app/README.md) |
| `src/` | Source and Dockerfile for the `web` and `api` images |
| `scripts/prune-interfaces.sh` | Removes network interfaces left by a crash. `mise run up` runs it |
| `tests/` in a stack or module | Its tests, against a mocked AWS |
| `scripts/test.sh` | Validates and tests every stack and module |
| `scripts/smoke.sh` | End-to-end test of the app |
| `.checkov.yaml` | Security scan settings, with a reason for every skipped rule |
| `.github/workflows/ci.yml` | CI: all checks, plus a full build and test in floci |

Each stack and module uses the same files: `main.tf`, `variables.tf`, `outputs.tf` and
`versions.tf`. Stacks add `providers.tf`, `backend.tf` and `terraform.tfvars`. Modules never
contain settings for one environment.

## Tasks

| Command | What it does |
|---|---|
| `mise run up` / `down` | Start or stop floci. Data is kept |
| `mise run bootstrap` | Create the state bucket |
| `mise run plan <stack>` | Show pending changes |
| `mise run apply <stack>` | Apply a stack |
| `mise run destroy <stack>` | Destroy a stack |
| `mise run smoke` | Test the app end to end |
| `mise run plan <stack> --env <env>` | Use another environment. Also works for `apply` and `destroy`. The default is `dev` |
| `mise run fmt` | Format Terraform files |
| `mise run test` | Validate and test every stack and module, without floci |
| `mise run check` | Everything in `test`, plus formatting, linting and a security scan |

## Three-tier app

```mermaid
flowchart TB
    browser([Browser]) -->|localhost:8080| alb

    subgraph vpc [VPC across two availability zones]
        subgraph public [Public subnets]
            alb[Load balancer]
        end
        subgraph private [Private subnets]
            web[web: nginx on ECS Fargate]
            api[api: Python on ECS Fargate]
        end
        subgraph database [Database subnets, no internet route]
            db[(PostgreSQL on RDS)]
        end
    end

    alb -->|everything else| web
    alb -->|/items, /items/*| api
    api -->|5432| db
    secret[Secrets Manager] -.->|database password| api
```

| Route | Result |
|---|---|
| `GET /` | Web page |
| `POST /items` | Create an item. Needs a non-empty `name` |
| `GET /items` | List the newest 100 items |
| `GET /items/{id}` | Get one item |
| `DELETE /items/{id}` | Delete one item |

**Change the code:** edit `src/`, then run `mise run apply app`. Images are
tagged with a hash of their source, so Terraform rebuilds, pushes and redeploys only what
changed.

**Read the logs:** `docker logs -f floci-floci-1 2>&1 | grep 'ecs:app-api'`

- Images are built for `arm64` (Apple Silicon). On an Intel machine, set
  `cpu_architecture` in `terraform/environments/dev/app/terraform.tfvars` before the first apply.
- Destroying `app` deletes the database and its data.
- Destroy `app` before `networking`, because it uses the VPC.
- If `destroy app` hangs on security groups, stop it, run `mise run down` and `mise run up`,
  then destroy again. That clears network interfaces left behind by a crash.
- `mise run down` leaves floci's image registry container running. It holds your images.

## Testing

| Layer | Command | What it proves | What it can't |
|---|---|---|---|
| Terraform tests | `mise run test` | The design is as intended: who may connect to what, where each part runs, how requests are routed | That AWS or floci accepts it |
| Security scan | `mise run check` | Known risky settings are fixed, or skipped for a stated reason | That the app itself is secure |
| Smoke test | `mise run smoke` | The page, API and database work together | That the network rules are right |

The Terraform tests matter most for the network rules. floci stores security groups but doesn't
enforce them on the load balancer or database, so the app would work here even with a rule
missing or wide open.

CI runs all three on every pull request. It also builds each stack from nothing in floci and
checks that a second plan has no changes.

## Add a stack

1. Create `terraform/environments/dev/<stack>/` and copy in `versions.tf`, `providers.tf` and
   `backend.tf` from `networking`.
2. In `backend.tf`, change `key` to `dev/<stack>/terraform.tfstate`. Two stacks sharing a key
   would overwrite each other's state.
3. Add your resources in `main.tf`, inputs in `variables.tf`, their values in
   `terraform.tfvars`, and outputs in `outputs.tf`. Then run `mise run apply <stack>`.
4. Add tests in the stack's `tests/`. `mise run test` finds them.

To use the VPC from another stack, copy the `terraform_remote_state` block from
`terraform/environments/dev/app/main.tf`.

If more than one stack or environment needs the same resources, put them in
`terraform/modules/<name>/` and call that.

## Add an environment

There is only `dev`, because one emulator has room for one copy of the app: a second would
clash on resource names and port 8080. For another emulator or a real AWS account:

1. Copy `terraform/environments/dev/` to `terraform/environments/<env>/`, without the
   `.terraform` folders or `app/moved.tf`.
2. Replace `dev/` with `<env>/` in every state key: both `backend.tf` files, and the
   `terraform_remote_state` block in `app/main.tf`.
3. Point the provider and backend settings at the new emulator or account.
4. Change the values in each `terraform.tfvars`.

For real AWS, also review the skipped rules in `.checkov.yaml`.

## Start over

This deletes everything in the emulator, including the database, images and remote state:

```sh
mise run destroy app
mise run down
docker rm -f floci-aws-ecr-registry
docker volume rm floci-aws-ecr-registry-data
rm -rf data
```

Then follow the quick start again from `mise run up`.
