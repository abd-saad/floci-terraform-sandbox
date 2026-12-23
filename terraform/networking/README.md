# networking stack

The network that the app runs in: one VPC with public, private and database subnets in two
availability zones. The [networking module](../modules/networking/README.md) creates all of
it and explains each tier.

Other stacks read this stack's outputs, such as the subnet IDs, from its state.

## Before you apply

The state bucket must exist: `mise run bootstrap`.

## Apply

```sh
mise run apply networking
```

The settings are in `envs/<env>/terraform.tfvars`. Changing `vpc_cidr_block` replaces the VPC
and everything in it.

## Destroy

```sh
mise run destroy networking
```

This deletes the VPC, its subnets, the NAT gateway and the VPC endpoints. Destroy [`app`](../app/README.md)
first, because it runs inside this network.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_availability_zone_count"></a> [availability\_zone\_count](#input\_availability\_zone\_count) | Number of availability zones to use, from 2 to 4 | `number` | n/a | yes |
| <a name="input_environment"></a> [environment](#input\_environment) | Name of the environment, used in tags | `string` | n/a | yes |
| <a name="input_vpc_cidr_block"></a> [vpc\_cidr\_block](#input\_vpc\_cidr\_block) | IP range of the VPC. Must be a /16 | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_database_subnet_group_name"></a> [database\_subnet\_group\_name](#output\_database\_subnet\_group\_name) | Name of the RDS subnet group |
| <a name="output_database_subnet_ids"></a> [database\_subnet\_ids](#output\_database\_subnet\_ids) | IDs of the database subnets |
| <a name="output_endpoint_security_group_id"></a> [endpoint\_security\_group\_id](#output\_endpoint\_security\_group\_id) | ID of the security group of the VPC endpoints, for outbound rules |
| <a name="output_private_subnet_ids"></a> [private\_subnet\_ids](#output\_private\_subnet\_ids) | IDs of the private subnets |
| <a name="output_public_subnet_ids"></a> [public\_subnet\_ids](#output\_public\_subnet\_ids) | IDs of the public subnets |
| <a name="output_s3_prefix_list_id"></a> [s3\_prefix\_list\_id](#output\_s3\_prefix\_list\_id) | ID of the list of S3 addresses, for outbound rules |
| <a name="output_vpc_cidr_block"></a> [vpc\_cidr\_block](#output\_vpc\_cidr\_block) | IP range of the VPC |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | ID of the VPC |
<!-- END_TF_DOCS -->
