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

## What it expects from the caller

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
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_availability_zone_count"></a> [availability\_zone\_count](#input\_availability\_zone\_count) | Number of availability zones to use, each with one subnet per tier | `number` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the VPC and the database subnet group, and the prefix of every other name | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource that supports them, next to its own Name tag | `map(string)` | `{}` | no |
| <a name="input_vpc_cidr_block"></a> [vpc\_cidr\_block](#input\_vpc\_cidr\_block) | IP range of the VPC. Must be a /16, because each subnet is a /24 within it | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_database_route_table_id"></a> [database\_route\_table\_id](#output\_database\_route\_table\_id) | ID of the route table of the database subnets, which has no route to the internet |
| <a name="output_database_subnet_group_name"></a> [database\_subnet\_group\_name](#output\_database\_subnet\_group\_name) | Name of the RDS subnet group |
| <a name="output_database_subnet_ids"></a> [database\_subnet\_ids](#output\_database\_subnet\_ids) | IDs of the database subnets, in zone order |
| <a name="output_nat_gateway_id"></a> [nat\_gateway\_id](#output\_nat\_gateway\_id) | ID of the NAT gateway that the private subnets share |
| <a name="output_private_subnet_ids"></a> [private\_subnet\_ids](#output\_private\_subnet\_ids) | IDs of the private subnets, in zone order |
| <a name="output_public_subnet_ids"></a> [public\_subnet\_ids](#output\_public\_subnet\_ids) | IDs of the public subnets, in zone order |
| <a name="output_vpc_cidr_block"></a> [vpc\_cidr\_block](#output\_vpc\_cidr\_block) | CIDR block of the VPC |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | ID of the VPC |
<!-- END_TF_DOCS -->
