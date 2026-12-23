# bootstrap stack

The S3 bucket where the other stacks keep their Terraform state. You create it once, before
anything else.

It keeps old versions of each state file, so a bad write can be undone, and blocks public
access.

## Its own state is local

This stack can't keep its state in a bucket that doesn't exist yet. So its state is a file on
your machine, `terraform.tfstate` in this folder. Git ignores it.

If you lose that file, the bucket still exists, but Terraform no longer knows about it. The
other stacks keep working.

## Before you apply

floci must be running: `mise run up`.

## Apply

```sh
mise run bootstrap
```

This stack has no environments. One bucket holds the state of all of them, each under its own
path: `<env>/<stack>/terraform.tfstate`.

If you change `state_bucket_name`, change the bucket name in the other stacks' `backend.tf`
and in the `terraform_remote_state` block in `terraform/app/main.tf` too.

## Destroying it

> **Warning:** this would delete the bucket, and with it the state of every other stack in every
> environment.

There is no `mise` command for it. Without that state, Terraform forgets everything the
other stacks created, but the resources stay. To clear the whole sandbox, see
[Start over](../../README.md#start-over).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_state_bucket_name"></a> [state\_bucket\_name](#input\_state\_bucket\_name) | Name of the S3 bucket for remote state. Each stack's backend.tf must match | `string` | `"tfstate"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_state_bucket_name"></a> [state\_bucket\_name](#output\_state\_bucket\_name) | Name of the S3 bucket that holds remote state |
<!-- END_TF_DOCS -->
