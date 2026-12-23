# networking module

The network that the other stacks run in: one VPC with three tiers of subnets, spread over
two to four availability zones.

It creates:

| Tier | Subnets | Way to the internet |
|---|---|---|
| Public | `x.x.4.0/24` and up | Internet gateway |
| Private | `x.x.0.0/24` and up | One shared NAT gateway, in the first zone |
| Database | `x.x.8.0/24` and up | None |

It also creates the RDS subnet group, and manages the default route table, security group
and network ACL that AWS adds to every VPC. The first two are kept empty, so anything that
isn't given its own gets no access.

What it expects from the caller:

- `vpc_cidr_block` is a `/16`. Changing it replaces the VPC and everything in it.
- `name` is unique among the RDS subnet groups in the region. Changing it replaces the
  subnet group.
- The provider's region has at least `availability_zone_count` zones.

## Usage

```hcl
module "networking" {
  source = "../modules/networking"

  name                    = "main"
  vpc_cidr_block          = "10.0.0.0/16"
  availability_zone_count = 2
}
```

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
