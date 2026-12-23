# Rules for AI agents

Terraform sandbox that runs against [floci](https://floci.io/floci/), a local AWS emulator.
See `README.md` for what it does and how to run it. These are the rules for changing it.

## Layout

| Put this | Here |
|---|---|
| A stack: something with its own state | `terraform/<stack>/`, with settings in `envs/<env>/terraform.tfvars` |
| A capability that stacks call | `terraform/modules/<name>/` |
| Application code | `src/<service>/`, with a Dockerfile |
| A script people run | `helpers/` |
| A script Terraform runs | `scripts/` in the module that runs it |

- Every stack and module has `README.md`, `main.tf`, `variables.tf`, `outputs.tf` and
  `versions.tf`. Only stacks have `providers.tf`, `backend.tf` and `envs/`. `bootstrap` has
  no `backend.tf` or `envs/`, because it creates the bucket that state is kept in.
- Name a module after a part of the architecture (`database`), never an AWS product (`rds`).
  Don't wrap a single resource in a module.
- Modules never call other modules. Stacks connect them.
- **No external modules.** Every module `source` is a path inside this repo.
- Rules about who may connect to whom live together in `terraform/app/security.tf`. A module
  that accepts connections creates its own security group and outputs its ID. Add new rules to
  `terraform/app/tests/app.tftest.hcl` too.

## Terraform style

- Names are `snake_case` and singular, and don't repeat the resource type. Use `this` only
  for the one resource of its type in a module.
- Every variable and output has a description, and every variable has a type.
- Put units in numeric names: `allocated_storage_gib`, `log_retention_days`.
- Give a variable a default only if one value suits every environment. Don't add a variable
  until someone needs to change the value.
- Build outputs from resource attributes, not from input variables.
- Use `for_each` with meaningful keys. Use `count` only for zero or one.
- One resource per security group rule, as specific as possible. Never `ingress` or `egress`
  blocks inside a security group.
- Shared tags go in the provider's `default_tags`. Resources set only their own tags.
- Modules set a minimum version (`>=`). Stacks also cap the provider's major version (`~>`).

## Safety

- Read every plan, and apply that exact plan. `mise run plan <stack>` saves it, and
  `terraform -chdir=terraform/<stack> apply .terraform/<env>.tfplan` applies it.
- If a plan would replace or destroy something you didn't expect, don't apply it. Find the
  cause, and ask if you can't fix it. Always ask before replacing `aws_db_instance`, because
  that deletes the data.
- Apply only when the task includes changing the live sandbox.
- Ask before you destroy a stack, delete `data/` or a state file, or run `terraform state`
  commands that change state.
- Rename or move resources with `moved` blocks. The plan must then show no changes.
- Don't apply or destroy from a commit older than this file. Older commits use different
  state keys for the same live resources.
- Only one agent at a time may use Terraform state, floci or Git. Agents working in parallel
  each keep to their own folder and run only offline checks.
- Never put a secret in code, `.tfvars` or logs.

## Before you say it's done

1. `mise run check` passes. It covers formatting, linting, security, docs and tests.
2. After a change to a live stack, `mise run smoke` passes and a second plan has no changes.
3. New behavior has a test. Break the code on purpose to see the test fail, and confirm that
   your edit really was applied before you trust the result.
4. The READMEs match the change.

If you skip a security rule in `.checkov.yaml`, write the reason next to it.

## What floci doesn't do

- It doesn't enforce security groups or IAM permissions in this setup, so a working app proves
  nothing about them. Only the Terraform tests do.
- Some services only store their settings: WAF doesn't filter traffic, and AWS Backup copies
  no data. Check floci's docs before adding a service.

## Git

- Commit only when asked. Don't add attribution lines such as `Co-Authored-By`.
- Leave `.claude/` out of commits.
