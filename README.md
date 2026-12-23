# floci sandbox

Terraform running against [floci](https://floci.io/floci/), a local AWS emulator.
Nothing here touches a real AWS account.

## Quick start

Needs Docker, `jq` and [mise](https://mise.jdx.dev), which installs Terraform and tflint.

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
| `terraform/networking/` | VPC, public and private and database subnets in two AZs, one NAT gateway |
| `terraform/app/` | Three-tier app: load balancer, ECS services and PostgreSQL. Needs `networking` |
| `terraform/app/src/` | Source and Dockerfile for the `web` and `api` images |
| `scripts/push-image.sh` | Builds an image and pushes it to floci's ECR. Terraform runs it |
| `scripts/prune-interfaces.sh` | Removes network interfaces left by a crash. `mise run up` runs it |
| `scripts/smoke.sh` | End-to-end test of the app |

## Tasks

| Command | What it does |
|---|---|
| `mise run up` / `down` | Start or stop floci. Data is kept |
| `mise run bootstrap` | Create the state bucket |
| `mise run plan <stack>` | Show pending changes |
| `mise run apply <stack>` | Apply a stack |
| `mise run destroy <stack>` | Destroy a stack |
| `mise run smoke` | Test the app end to end |
| `mise run fmt` | Format Terraform files |
| `mise run check` | Check formatting, validate and lint |

## Three-tier app

```
Browser → http://localhost:8080
             │
  public     │  Load balancer
  subnets    │    /items, /items/*  → api      everything else → web
             ▼
  private    ECS Fargate: web (nginx page)   api (Python)
  subnets                                      │
                                               ▼
  database   RDS PostgreSQL (no internet route)
  subnets
```

| Route | Result |
|---|---|
| `GET /` | Web page |
| `POST /items` | Create an item. Needs a non-empty `name` |
| `GET /items` | List the newest 100 items |
| `GET /items/{id}` | Get one item |
| `DELETE /items/{id}` | Delete one item |

**Change the code:** edit `terraform/app/src/`, then run `mise run apply app`. Images are
tagged with a hash of their source, so Terraform rebuilds, pushes and redeploys only what
changed.

**Read the logs:** `docker logs -f floci-floci-1 2>&1 | grep 'ecs:app-api'`

- floci doesn't enforce security groups on the load balancer or database, so a working app
  here doesn't prove the network rules are right.
- Images are built for `arm64` (Apple Silicon). On an Intel machine, change it in
  `terraform/app/ecs.tf` and `scripts/push-image.sh`.
- Destroying `app` deletes the database and its data.
- Destroy `app` before `networking`, because it uses the VPC.
- If `destroy app` hangs on security groups, stop it, run `mise run down` and `mise run up`,
  then destroy again. That clears network interfaces left behind by a crash.
- `mise run down` leaves floci's image registry container running. It holds your images.

## Add a stack

1. Create `terraform/<stack>/` and copy in `provider.tf` and `backend.tf` from `networking`.
2. In `backend.tf`, change `key` to `<stack>/terraform.tfstate`. Two stacks sharing a key
   would overwrite each other's state.
3. Add your resources, then run `mise run apply <stack>`.

To use the VPC from another stack, copy the `terraform_remote_state` block from
`terraform/app/main.tf`.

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
