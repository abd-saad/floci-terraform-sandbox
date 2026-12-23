# load-balancer module

A public HTTPS entry point that sends each request to the right service, based on its path.

It creates:

- an application load balancer with an HTTPS listener
- an HTTP listener that only redirects to HTTPS
- a security group for the load balancer
- a target group with a health check for each service
- a listener rule for each service that has `path_patterns`

Requests that match no path pattern go to `default_service`.

## What it expects from the caller

- **Security group rules.** The module creates none, so nothing can connect until the caller
  adds them to `security_group_id`.
- A certificate that has been issued. Real AWS refuses one that is still pending.
- Subnets in at least two availability zones.
- Services that register their containers by IP address, as ECS does on Fargate.

## Usage

```hcl
module "load_balancer" {
  source = "../modules/load-balancer"

  name            = "app"
  vpc_id          = var.vpc_id
  subnet_ids      = var.public_subnet_ids
  https_port      = 8443
  http_port       = 8080
  certificate_arn = var.certificate_arn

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
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_certificate_arn"></a> [certificate\_arn](#input\_certificate\_arn) | ARN of the certificate for HTTPS. It must be issued already | `string` | n/a | yes |
| <a name="input_default_service"></a> [default\_service](#input\_default\_service) | Name of the service that gets every request no path pattern matches | `string` | n/a | yes |
| <a name="input_http_port"></a> [http\_port](#input\_http\_port) | Port that only redirects to the HTTPS port | `number` | n/a | yes |
| <a name="input_https_port"></a> [https\_port](#input\_https\_port) | Port that serves the app | `number` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the load balancer, also used to name its security group and target groups | `string` | n/a | yes |
| <a name="input_services"></a> [services](#input\_services) | Services behind the load balancer, by name. `port` and `health_path` belong to the<br/>containers. Requests that match `path_patterns` go to that service, and the lowest<br/>`priority` is checked first. | <pre>map(object({<br/>    port          = number<br/>    health_path   = string<br/>    path_patterns = optional(list(string), [])<br/>    priority      = optional(number)<br/>  }))</pre> | n/a | yes |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | IDs of the subnets for the load balancer, in at least two availability zones | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource | `map(string)` | `{}` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | ID of the VPC the load balancer and its services run in | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the load balancer |
| <a name="output_default_target_group_arn"></a> [default\_target\_group\_arn](#output\_default\_target\_group\_arn) | ARN of the target group that gets every request no path pattern matches |
| <a name="output_http_port"></a> [http\_port](#output\_http\_port) | Port that only redirects to the HTTPS port |
| <a name="output_https_port"></a> [https\_port](#output\_https\_port) | Port that serves the app |
| <a name="output_path_patterns"></a> [path\_patterns](#output\_path\_patterns) | Path patterns that lead to each service, by service name |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | ID of the load balancer's security group. It has no rules of its own |
| <a name="output_subnet_ids"></a> [subnet\_ids](#output\_subnet\_ids) | IDs of the subnets the load balancer is in |
| <a name="output_target_group_arns"></a> [target\_group\_arns](#output\_target\_group\_arns) | ARN of each service's target group, by service name |
<!-- END_TF_DOCS -->
