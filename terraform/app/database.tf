resource "aws_db_instance" "this" {
  identifier     = local.name
  engine         = "postgres"
  engine_version = "16"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  auto_minor_version_upgrade = true

  db_name  = "app"
  username = "app"
  port     = 5432

  # AWS generates the password and keeps it in Secrets Manager.
  manage_master_user_password = true

  db_subnet_group_name   = local.networking.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.tier["database"].id]
  publicly_accessible    = false

  # Sandbox only: destroying the stack deletes the data.
  skip_final_snapshot   = true
  copy_tags_to_snapshot = true

  tags = local.tags
}
