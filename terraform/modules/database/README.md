# database module

A PostgreSQL database for one app, reachable only from inside the VPC.

> **Warning:** destroying this module deletes the database and its data. So does any change
> that replaces the instance, such as a new `database_name` or `username`. No final snapshot
> is taken. Read the plan before you apply it.

It creates:

- an encrypted PostgreSQL instance on RDS, with no public access
- a security group for the instance, with no rules

AWS generates the password and keeps it in Secrets Manager. The module only returns the
secret's ARN.

## What it expects from the caller

- a VPC, and a database subnet group in that VPC
- an inbound rule on `security_group_id` for whoever needs to connect. Until then, nobody can

## Usage

```hcl
module "database" {
  source = "../modules/database"

  name                  = "app"
  vpc_id                = "vpc-0123456789abcdef0"
  subnet_group_name     = "database"
  engine_version        = "16"
  instance_class        = "db.t4g.micro"
  allocated_storage_gib = 20
  database_name         = "app"
  username              = "app"
}

resource "aws_vpc_security_group_ingress_rule" "database" {
  description                  = "From the api tier"
  security_group_id            = module.database.security_group_id
  referenced_security_group_id = aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = module.database.port
  to_port                      = module.database.port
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
| <a name="input_allocated_storage_gib"></a> [allocated\_storage\_gib](#input\_allocated\_storage\_gib) | Database storage, in GiB | `number` | n/a | yes |
| <a name="input_database_name"></a> [database\_name](#input\_database\_name) | Name of the database created inside the instance. Changing it replaces the instance | `string` | n/a | yes |
| <a name="input_engine_version"></a> [engine\_version](#input\_engine\_version) | PostgreSQL version | `string` | n/a | yes |
| <a name="input_instance_class"></a> [instance\_class](#input\_instance\_class) | RDS instance size | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the database instance, also used to name its security group | `string` | n/a | yes |
| <a name="input_subnet_group_name"></a> [subnet\_group\_name](#input\_subnet\_group\_name) | Name of the database subnet group, in the same VPC | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource | `map(string)` | `{}` | no |
| <a name="input_username"></a> [username](#input\_username) | Name of the main database user. Changing it replaces the instance | `string` | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | ID of the VPC the database runs in | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_address"></a> [address](#output\_address) | Hostname of the database, without the port |
| <a name="output_database_name"></a> [database\_name](#output\_database\_name) | Name of the database inside the instance |
| <a name="output_endpoint"></a> [endpoint](#output\_endpoint) | Hostname and port of the database, as host:port |
| <a name="output_port"></a> [port](#output\_port) | Port the database listens on |
| <a name="output_secret_arn"></a> [secret\_arn](#output\_secret\_arn) | ARN of the Secrets Manager secret that holds the username and password, as JSON |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | ID of the database's security group, for the caller to add rules to |
| <a name="output_subnet_group_name"></a> [subnet\_group\_name](#output\_subnet\_group\_name) | Name of the subnet group the database runs in |
| <a name="output_username"></a> [username](#output\_username) | Name of the main database user |
<!-- END_TF_DOCS -->
