# load-balancer module

A public HTTP entry point that sends each request to the right service, based on its path.

It creates:

- an application load balancer with one HTTP listener
- a security group for the load balancer
- a target group with a health check for each service
- a listener rule for each service that has `path_patterns`

Requests that match no path pattern go to `default_service`.

## What it expects from the caller

- **Security group rules.** The module creates none, so nothing can connect until the caller
  adds them to `security_group_id`.
- Subnets in at least two availability zones.
- Services that register their containers by IP address, as ECS does on Fargate.

## Usage

```hcl
module "load_balancer" {
  source = "../modules/load-balancer"

  name          = "app"
  vpc_id        = var.vpc_id
  subnet_ids    = var.public_subnet_ids
  listener_port = 8080

  default_service = "web"
  services = {
    web = {
      port        = 80
      health_path = "/"
    }

    api = {
      port          = 8000
      health_path   = "/health"
      path_patterns = ["/items", "/items/*"]
      priority      = 10
    }
  }
}
```

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
