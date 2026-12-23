# floci sandbox

A small web app on AWS, built with Terraform and run entirely on your own machine against
[floci](https://floci.io/floci/), a local AWS emulator. Nothing here touches a real AWS
account or costs money.

- **A three-tier app:** a web page, an API and a PostgreSQL database, behind a load balancer.
- **Background work:** new items go through an SQS queue to a worker. Jobs that keep failing are
  set aside on a second queue, and an alarm reports them.
- **File attachments:** the browser sends files straight to a private S3 bucket and back, with
  links that work for five minutes.
- **HTTPS:** with a certificate from ACM. Plain HTTP redirects to it.
- **The AWS design you would expect:** a VPC with public, private and database subnets,
  containers on ECS Fargate, a database on RDS, and its password in Secrets Manager.
- **Small stacks and modules:** the network and the app have separate state, and every
  module lives in this repo.
- **Settings per environment:** one folder of settings for each environment.
- **Tests at three levels:** a mocked AWS, a security scan and the running app.
- **CI:** every pull request is checked, and built from nothing in floci.

AI agents: read [AGENTS.md](AGENTS.md) before you change anything.

## Quick start

You need Docker, `jq`, `curl` and [mise](https://mise.jdx.dev), which installs Terraform and
the other tools.

On an Intel machine, first set `cpu_architecture = "X86_64"` in
`terraform/app/envs/dev/terraform.tfvars`. The default is for Apple Silicon and other ARM
machines. Choose before the first apply, because changing it later doesn't rebuild the images.

```sh
mise trust && mise install
mise run up                 # start floci on localhost:4566
mise run bootstrap          # create the bucket for Terraform state
mise run apply networking   # create the VPC
mise run apply app          # build the images and create the app (a few minutes)
mise run smoke              # test it
```

Terraform shows its plan and asks before it changes anything. Read the plan, then type `yes`.

- **App:** <https://localhost:8443>. Your browser warns that it doesn't trust the certificate,
  because floci signed it itself. That is expected here, so continue to the page.
  <http://localhost:8080> leads to the same place.
- **Web console:** <http://localhost:4566/_floci/ui>, to look at the AWS resources. It starts
  on your first visit.

## Architecture

```mermaid
flowchart TB
    browser([Browser]) -->|HTTPS, localhost:8443| alb

    subgraph vpc [VPC across two availability zones]
        subgraph public [Public subnets]
            alb[Load balancer]
        end
        subgraph private [Private subnets]
            web[web: nginx on ECS Fargate]
            api[api: Python on ECS Fargate]
            worker[worker: Python on ECS Fargate]
        end
        subgraph database [Database subnets, no internet route]
            db[(PostgreSQL on RDS)]
        end
    end

    alb -->|everything else| web
    alb -->|/items, /items/*| api
    api -->|5432| db
    api -->|adds jobs| queue[[SQS job queue]]
    queue -->|jobs| worker
    worker -->|5432| db
    queue -.->|after 3 failed tries| dead[[Dead-letter queue]]
    browser <-->|files, with short-lived links| files[(S3 attachments)]
    api -->|signs links, deletes files| files
    dead -.->|alarm| alerts[[SNS topic and alerts queue]]
    secret[Secrets Manager] -.->|database password| api & worker
```

### What happens when you add an item

1. You type a name on the page and select **Add**. The page came from the `web` service.
2. The browser sends `POST /items` to the load balancer over HTTPS.
3. The path matches `/items`, so the load balancer passes the request to the `api` service.
4. The API checks that the name isn't empty, puts a job on the queue and saves the item as
   `pending` in PostgreSQL. ECS gave it the database password from Secrets Manager when the
   container started.
5. The API answers `201`, and the page loads the list again with `GET /items`.
6. The worker takes the job and marks the item `ready`. The page checks every second until then.

The worker does nothing else yet. It stands in for slow work, such as resizing a picture. If a
job fails three times, SQS moves it to the dead-letter queue, where it stays for 14 days. Within about a minute, an
alarm sends an alert to an SNS topic, which passes it on to a queue.

### What happens when you attach a file

1. The page asks the API for an upload link. The API signs one that works for five minutes, for
   that item and that file size only.
2. The browser sends the file straight to S3, without going through the API.
3. The page tells the API, which checks that the file is there and saves its name.

Downloads work the same way. Each item has at most one file, of up to 10 MiB. Deleting the item
deletes its file, but S3 keeps old versions for 30 days. If an upload finishes after its item was
deleted and the page is already closed, that file stays in the bucket.

### Routes

| Route | Result |
|---|---|
| `GET /` | Web page |
| `POST /items` | Create an item. Needs a non-empty `name` |
| `GET /items` | List the newest 100 items |
| `GET /items/{id}` | Get one item, with its `status`: `pending` or `ready` |
| `DELETE /items/{id}` | Delete one item and its file |
| `POST /items/{id}/attachment` | Get a link to upload a file. Needs its `name` and `size` |
| `PUT /items/{id}/attachment` | Save the file's `name` after the upload |
| `GET /items/{id}/attachment` | Get a link to download the file |

## Layout

A **stack** is a folder you apply, with its own state. A **module** is a building block that
stacks call.

| Stack | What it holds |
|---|---|
| [`terraform/bootstrap/`](terraform/bootstrap/README.md) | The S3 bucket for the other stacks' state |
| [`terraform/networking/`](terraform/networking/README.md) | The network |
| [`terraform/app/`](terraform/app/README.md) | The app, and the rules for who may connect to whom |

| Module | What it creates |
|---|---|
| [`networking`](terraform/modules/networking/README.md) | VPC, subnets, routes and private connections to AWS services |
| [`load-balancer`](terraform/modules/load-balancer/README.md) | Load balancer that picks a service by path |
| [`service`](terraform/modules/service/README.md) | One service on ECS, with its image |
| [`database`](terraform/modules/database/README.md) | PostgreSQL database |
| [`job-queue`](terraform/modules/job-queue/README.md) | Queue for background jobs, one for jobs that keep failing, and its alarm |
| [`attachments`](terraform/modules/attachments/README.md) | Private bucket for files that people attach |
| [`alerts`](terraform/modules/alerts/README.md) | Topic for alerts, and a queue that keeps them |

| Everything else | What it does |
|---|---|
| `src/web/` | The web page: one HTML file served by nginx |
| `src/api/` | The API, in Python |
| `src/worker/` | The worker, in Python |
| `helpers/smoke.sh` | Tests the running app |
| `helpers/test.sh` | Validates and tests every stack and module |
| `helpers/docs.sh` | Updates or checks the tables in the stack and module READMEs |
| `helpers/check-modules.sh` | Checks that every module comes from this repo |
| `helpers/prune-interfaces.sh` | Removes network interfaces left by a crash. `mise run up` runs it |
| `terraform/_aws/` | The `floci` AWS profile. Its `test`/`test` credentials are dummies |
| `compose.yaml` | Runs floci, with data saved in `data/` |
| `mise.toml` | Tool versions and commands |
| `.checkov.yaml` | Security scan settings, with a reason for each skipped rule |
| `.pre-commit-config.yaml` | The checks that `mise run hooks` sets up |
| `.github/workflows/ci.yml` | CI |

## Commands

| Command | What it does |
|---|---|
| `mise run up` / `mise run down` | Start or stop floci. Data is kept |
| `mise run bootstrap` | Create the state bucket |
| `mise run plan <stack>` | Show pending changes, and save them as a plan |
| `mise run apply <stack>` | Apply a stack |
| `mise run destroy <stack>` | Destroy a stack |
| `mise run smoke` | Test the running app. Takes one to three minutes |
| `mise run test` | Validate every stack and module, and run their tests. Doesn't need floci |
| `mise run check` | Everything in `test`, plus formatting, linting, docs, a security scan and a check that no module comes from outside this repo |
| `mise run fmt` | Format the Terraform files |
| `mise run docs` | Update the tables of inputs and outputs in the stack and module READMEs |
| `mise run hooks` | Optional: install Git hooks, which run the checks that match your changes before each commit |

`<stack>` is `networking` or `app`. `plan`, `apply` and `destroy` use the `dev` environment.
Add `--env` for another one: `mise run plan app --env <env>`.

## How to

### Change the code

Edit `src/`, then run `mise run apply app`. Each image is tagged with a hash of its source, so
Terraform rebuilds and redeploys only the services you changed.

### Read the logs

```sh
docker logs -f floci-floci-1 2>&1 | grep 'ecs:app-api'
```

Use `ecs:app-web` for the web page, or `ecs:app-worker` for the worker.

### Read the alerts

```sh
curl -s localhost:4566 --aws-sigv4 aws:amz:us-east-1:sqs --user test:test \
  -H 'Content-Type: application/x-amz-json-1.0' -H 'X-Amz-Target: AmazonSQS.ReceiveMessage' \
  -d '{"QueueUrl": "http://floci:4566/000000000000/app-alerts", "VisibilityTimeout": 0}' |
  jq '.Messages[]?.Body | fromjson'
```

It prints one alert, or nothing if there are none. The alert stays on the queue.

### Add a service

A service is a container that keeps running. `web` and `api` are behind the load balancer, and
`worker` isn't. For one called `orders`:

1. Put its code and a `Dockerfile` in `src/orders/`.
2. Add `orders` to `local.services` in `terraform/app/locals.tf`. The name must match the
   folder. Set:
   - for a service behind the load balancer, `port`, and a `health_path` that answers `200`
   - `security_group_description`, and a `purpose` for its tags
   - with a `port`, also `path_patterns`, the paths it serves, and a `priority` no other
     service uses. Without them no request reaches the service, and ECS refuses to start it.
3. If it needs settings, add them to `local.environment` in the same file. Passwords go in
   `local.secrets`. Its start-up role can then read the database password. Any other secret
   needs its own permission in `terraform/app/iam.tf`.
4. In `terraform/app/security.tf`, add its group to `security_group_ids`. Add each connection it
   accepts or opens to `connections`, such as `orders-to-database`. The rules for both sides
   come from that. Its way to S3 and to the services in `interface_endpoints` in
   `terraform/networking/main.tf` is added automatically. If it needs another AWS service, add
   that there first and run `mise run apply networking`.
5. If its code calls AWS, add it to `local.task_roles` in `terraform/app/iam.tf`, and allow only
   the actions it needs:
   - for the job queue, in `local.queue_actions`
   - for anything else, with a policy like `attachments`. Add that policy to `depends_on` of
     `module "service"` in `terraform/app/main.tf` too.
6. Update `terraform/app/tests/app.tftest.hcl`:
   - Copy the `override_resource` blocks of a similar service: security group, ECR repository, log
     group, target group and roles. If one is missing, the tests fail with "Unknown condition
     value".
   - Add the service to the expected connections, roles, passwords, paths and queue permissions.
7. Add its paths to `helpers/smoke.sh`.
8. Run `mise run check`, `mise run apply app` and `mise run smoke`.

### Add a module

Add one when a part of the architecture has several resources that belong together. Don't wrap
a single resource.

1. Create `terraform/modules/<name>/` with `main.tf`, `variables.tf`, `outputs.tf`,
   `versions.tf` and `README.md`. Copy `versions.tf` from another module.
2. End the README with the lines `<!-- BEGIN_TF_DOCS -->` and `<!-- END_TF_DOCS -->`, then
   run `mise run docs` to fill in the tables between them.
3. Add tests in the module's `tests/` folder. `mise run test` finds them.
4. Call it from a stack with `source = "../modules/<name>"`. Modules don't call each other,
   and modules from outside this repo aren't allowed.

### Add a stack

Add one when something should be applied and destroyed on its own.

1. Create `terraform/<stack>/` and copy in `versions.tf`, `providers.tf` and `backend.tf` from
   `terraform/networking/`. Fix the path in the comment in `backend.tf`. There is no state key
   to change, because the commands build it from the environment and stack names.
2. Add `main.tf`, `variables.tf`, `outputs.tf`, and the settings in
   `envs/dev/terraform.tfvars`. The commands need that file.
3. Add a `README.md` that ends with the same two marker lines as a module's, and run
   `mise run docs`.
4. To use the VPC, copy the `terraform_remote_state` block from `terraform/app/main.tf`. It
   needs an `environment` variable.
5. Add tests in the stack's `tests/` folder if it makes design choices of its own.
6. Run `mise run apply <stack>`. Commit the `.terraform.lock.hcl` file it creates.
7. Add the stack to `.github/workflows/ci.yml`, which names each stack it builds.

### Add an environment

One emulator has room for only one environment. A second would clash on resource names and
ports 8080 and 8443. So this is for another emulator or a real AWS account.

1. In both `terraform/networking/` and `terraform/app/`, create `envs/<env>/terraform.tfvars`.
   Copy the `dev` one and change the values.
2. Set `environment` to the same name as the folder. The app uses it to find the network's
   state.
3. Point the provider and state settings at the new emulator or account. They are shared by
   all environments. For real AWS, see
   [Before you use a real AWS account](#before-you-use-a-real-aws-account).
4. Add `--env <env>` to `plan`, `apply` and `destroy`. Each environment gets its own state
   automatically, at `<env>/<stack>/terraform.tfstate`.

`mise run smoke` has no `--env`. It tests the environment you last used with the `app` stack.

## Testing

| Layer | Command | What it proves | What it can't prove |
|---|---|---|---|
| Terraform tests | `mise run test` | The design is as intended: who may connect to what, where each part runs, how requests are routed | That AWS or floci accepts it |
| Security scan | `mise run check` | Known risky settings are fixed, or skipped for a stated reason | That the app itself is secure |
| Smoke test | `mise run smoke` | The page, API, database, queue, worker and file storage work together, and a broken job is set aside and raises an alert | That the network rules are right |

The Terraform tests matter most for the network rules. The app would work in floci even with
a rule missing or wide open, so only these tests catch that mistake.

CI runs all three on every pull request. It also builds each stack from nothing in floci and
checks that a second plan has no changes.

## floci compared with real AWS

### What isn't enforced here

- **Security groups.** floci stores the rules but doesn't filter traffic with them in this
  setup.
- **Permissions.** floci accepts any credentials and doesn't check IAM policies in this setup.
  A missing permission shows up only on real AWS.

So an app that works here can still fail on AWS, or be more open than you think.

### Before you use a real AWS account

This code is written for a disposable sandbox. Change at least this first:

- **Endpoints and credentials.** Everything points at floci with dummy credentials. Change:
  - the profile in `terraform/_aws/`
  - `providers.tf` in every stack
  - `backend.tf` in `networking` and `app`
  - the `terraform_remote_state` block in `terraform/app/main.tf`

  Remove the `skip_*` and path-style settings too. Never commit real credentials.
- **Links to files.** They point at floci. Set `s3_public_endpoint` in `terraform/app/locals.tf` to
  `""`.
- **Attachments.** Bucket names are shared by everyone on AWS, so `app-attachments` is probably
  taken. Change it in `terraform/app/main.tf`. Destroying the app also deletes all files.
- **State bucket name.** `tfstate` must be a name nobody else on AWS uses. Change it in
  `terraform/bootstrap/variables.tf`, both `backend.tf` files and the
  `terraform_remote_state` block.
- **HTTPS.** The certificate is for `localhost`, which AWS won't issue. You need a domain, a DNS
  record that proves it is yours, and ports 443 and 80 instead of 8443 and 8080. Behind the load
  balancer, traffic is plain HTTP inside the VPC.
- **Public access.** The load balancer accepts connections from anywhere. Here only your own
  machine can reach it, but on AWS the whole internet can, and the API has no login.
- **App address.** `app_url` in `terraform/app/locals.tf` is always `localhost`. The smoke test
  and the upload rules use it.
- **Database password.** RDS changes it every seven days, but a container only reads it when it
  starts. Redeploy after each change, or read the secret when connecting. The API and worker
  also log in as the database's main user, so create one with fewer rights.
- **Image registry login.** Terraform keeps it in the state, where it works for 12 hours. Limit
  who can read the state bucket.
- **Alerts.** They only go to a queue, which nobody watches. Subscribe an email address or a chat
  tool to the SNS topic in `terraform/modules/alerts/main.tf`.
- **Losing data.** In `terraform/modules/database/main.tf`, turn on deletion protection, take a
  final snapshot and set how long to keep backups. In `terraform/modules/service/main.tf`,
  `force_delete` lets Terraform delete a repository that still holds images.
- **Skipped security rules.** Review each one in `.checkov.yaml`, and the `checkov:skip`
  comments in the Terraform files.
- **Outages.** There is one NAT gateway, one database instance and one container per service.
  If one fails, there is no spare.
- **Costs.** The NAT gateway, VPC endpoints, load balancer, database and containers cost money for as long as
  they exist, even when nobody uses the app. Destroy what you don't need.

## Troubleshooting

- **Uploads fail in Safari.** Safari may block a secure page from sending files to floci's plain
  HTTP address. Use Chrome or Firefox.
- **Port 8443 or 8080 is in use.** Another program has it. Stop that program, or change the port
  in both `compose.yaml` and `terraform/app/locals.tf`.
- **`mise run destroy app` hangs on security groups.** Stop it, run `mise run down` and
  `mise run up`, then destroy again. That clears network interfaces left behind by a crash.
- **`mise run destroy networking` fails.** Destroy `app` first, because it uses the VPC.
- **"No app_url output" from the smoke test.** Run `mise run apply app` first.
- **"No settings for stack …".** Check the stack and environment names. `bootstrap` has no
  environments, so `plan`, `apply` and `destroy` don't work on it.
- **A container is still running after `mise run down`.** That is floci's image registry. It
  holds your images, so leave it.

### Start over

> **Warning:** destroying `app` deletes the database, its data and all attached files. The steps
> below delete everything in the emulator: the database, the images and the Terraform state.

```sh
mise run destroy app
mise run down
docker rm -f floci-aws-ecr-registry
docker volume rm floci-aws-ecr-registry-data
rm -rf data
```

floci also keeps a Docker volume with the data of every database it ever made. With floci
running, this lists the ones that are no longer in use. Delete them with `docker volume rm`:

```sh
docker volume ls --filter name=floci-aws-rds-db --filter dangling=true
```

Then follow the [quick start](#quick-start) again from `mise run up`.
