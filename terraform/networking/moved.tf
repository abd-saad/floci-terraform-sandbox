# These resources used to be in the external module terraform-aws-modules/vpc.
moved {
  from = module.vpc.aws_vpc.this[0]
  to   = module.networking.aws_vpc.this
}

moved {
  from = module.vpc.aws_internet_gateway.this[0]
  to   = module.networking.aws_internet_gateway.this
}

moved {
  from = module.vpc.aws_eip.nat[0]
  to   = module.networking.aws_eip.nat
}

moved {
  from = module.vpc.aws_nat_gateway.this[0]
  to   = module.networking.aws_nat_gateway.this
}

moved {
  from = module.vpc.aws_db_subnet_group.database[0]
  to   = module.networking.aws_db_subnet_group.database
}

moved {
  from = module.vpc.aws_route_table.public[0]
  to   = module.networking.aws_route_table.public
}

moved {
  from = module.vpc.aws_route_table.private[0]
  to   = module.networking.aws_route_table.private
}

moved {
  from = module.vpc.aws_route_table.database[0]
  to   = module.networking.aws_route_table.database
}

moved {
  from = module.vpc.aws_route.public_internet_gateway[0]
  to   = module.networking.aws_route.public_internet_gateway
}

moved {
  from = module.vpc.aws_route.private_nat_gateway[0]
  to   = module.networking.aws_route.private_nat_gateway
}

moved {
  from = module.vpc.aws_default_network_acl.this[0]
  to   = module.networking.aws_default_network_acl.this
}

moved {
  from = module.vpc.aws_default_security_group.this[0]
  to   = module.networking.aws_default_security_group.this
}

moved {
  from = module.vpc.aws_default_route_table.default[0]
  to   = module.networking.aws_default_route_table.this
}

moved {
  from = module.vpc.aws_subnet.public[0]
  to   = module.networking.aws_subnet.public["us-east-1a"]
}

moved {
  from = module.vpc.aws_subnet.public[1]
  to   = module.networking.aws_subnet.public["us-east-1b"]
}

moved {
  from = module.vpc.aws_subnet.private[0]
  to   = module.networking.aws_subnet.private["us-east-1a"]
}

moved {
  from = module.vpc.aws_subnet.private[1]
  to   = module.networking.aws_subnet.private["us-east-1b"]
}

moved {
  from = module.vpc.aws_subnet.database[0]
  to   = module.networking.aws_subnet.database["us-east-1a"]
}

moved {
  from = module.vpc.aws_subnet.database[1]
  to   = module.networking.aws_subnet.database["us-east-1b"]
}

moved {
  from = module.vpc.aws_route_table_association.public[0]
  to   = module.networking.aws_route_table_association.public["us-east-1a"]
}

moved {
  from = module.vpc.aws_route_table_association.public[1]
  to   = module.networking.aws_route_table_association.public["us-east-1b"]
}

moved {
  from = module.vpc.aws_route_table_association.private[0]
  to   = module.networking.aws_route_table_association.private["us-east-1a"]
}

moved {
  from = module.vpc.aws_route_table_association.private[1]
  to   = module.networking.aws_route_table_association.private["us-east-1b"]
}

moved {
  from = module.vpc.aws_route_table_association.database[0]
  to   = module.networking.aws_route_table_association.database["us-east-1a"]
}

moved {
  from = module.vpc.aws_route_table_association.database[1]
  to   = module.networking.aws_route_table_association.database["us-east-1b"]
}
