# floci sandbox

Terraform running against [floci](https://floci.io/floci/), a local AWS emulator.
Nothing here touches a real AWS account.

## Quick start

Needs Docker and [mise](https://mise.jdx.dev), which installs Terraform and tflint.

```sh
mise trust && mise install
mise run up                 # start floci on localhost:4566
mise run bootstrap          # create the state bucket
mise run apply networking   # create the VPC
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

## Tasks

| Command | What it does |
|---|---|
| `mise run up` / `down` | Start or stop floci. Data is kept |
| `mise run bootstrap` | Create the state bucket |
| `mise run plan <stack>` | Show pending changes |
| `mise run apply <stack>` | Apply a stack |
| `mise run destroy <stack>` | Destroy a stack |
| `mise run fmt` | Format Terraform files |
| `mise run check` | Check formatting, validate and lint |

## Add a stack

1. Create `terraform/<stack>/` and copy in `provider.tf` and `backend.tf` from `networking`.
2. In `backend.tf`, change `key` to `<stack>/terraform.tfstate`. Two stacks sharing a key
   would overwrite each other's state.
3. Add your resources, then run `mise run apply <stack>`.

To use the VPC from another stack:

```hcl
data "terraform_remote_state" "networking" {
  backend = "s3"

  config = {
    bucket                      = "tfstate"
    key                         = "networking/terraform.tfstate"
    region                      = "us-east-1"
    profile                     = "floci"
    shared_config_files         = ["../_aws/conf"]
    shared_credentials_files    = ["../_aws/creds"]
    endpoints                   = { s3 = "http://localhost:4566" }
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    use_path_style              = true
  }
}

# data.terraform_remote_state.networking.outputs.private_subnet_ids
```

## Start over

This deletes everything in the emulator, including remote state:

```sh
mise run down
rm -rf data
mise run up
mise run bootstrap
mise run apply networking
```
