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
mise run apply app          # create the items API
mise run smoke              # test it (the first run downloads the Lambda image)
```

Web console: open <http://localhost:4566/_floci/ui>. It starts on first visit.

## Layout

| Path | What it does |
|---|---|
| `compose.yaml` | Runs floci, with data saved in `./data` |
| `mise.toml` | Tool versions and tasks |
| `terraform/_aws/` | `floci` AWS profile. The `test`/`test` credentials are dummies |
| `terraform/bootstrap/` | S3 bucket for remote state. Keeps its own state locally |
| `terraform/networking/` | VPC, public and private subnets in two AZs, one NAT gateway |
| `terraform/app/` | Items API: API Gateway, Lambda (Python) and DynamoDB. Needs `networking` |
| `scripts/smoke.sh` | End-to-end test of the items API |

## Tasks

| Command | What it does |
|---|---|
| `mise run up` / `down` | Start or stop floci. Data is kept |
| `mise run bootstrap` | Create the state bucket |
| `mise run plan <stack>` | Show pending changes |
| `mise run apply <stack>` | Apply a stack |
| `mise run destroy <stack>` | Destroy a stack |
| `mise run smoke` | Test the items API end to end |
| `mise run fmt` | Format Terraform files |
| `mise run check` | Check formatting, validate and lint |

## Items API

```sh
URL=$(terraform -chdir=terraform/app output -raw api_url)
curl -X POST "$URL/items" -d '{"name":"first"}'
curl "$URL/items"
```

| Route | Result |
|---|---|
| `POST /items` | Create an item. Needs a non-empty `name` |
| `GET /items` | List up to 100 items |
| `GET /items/{id}` | Get one item |
| `DELETE /items/{id}` | Delete one item |

- The function is attached to the private subnets, but floci doesn't enforce security
  groups or NAT. A working call here doesn't prove the network rules are right.
- Lambda is set to `arm64` for Apple Silicon. On an Intel machine, change
  `architectures` in `terraform/app/lambda.tf` to `x86_64`.
- Destroy `app` before `networking`, because it uses the VPC.

## Add a stack

1. Create `terraform/<stack>/` and copy in `provider.tf` and `backend.tf` from `networking`.
2. In `backend.tf`, change `key` to `<stack>/terraform.tfstate`. Two stacks sharing a key
   would overwrite each other's state.
3. Add your resources, then run `mise run apply <stack>`.

To use the VPC from another stack, copy the `terraform_remote_state` block from
`terraform/app/main.tf`.

## Start over

This deletes everything in the emulator, including remote state:

```sh
mise run down
rm -rf data
mise run up
mise run bootstrap
mise run apply networking
mise run apply app
```
