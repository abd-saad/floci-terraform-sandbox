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

It expects from the caller:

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
<!-- END_TF_DOCS -->
