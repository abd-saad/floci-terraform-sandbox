resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = "postgres"
  engine_version = var.database_engine_version
  instance_class = var.database_instance_class

  allocated_storage = var.database_allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true

  auto_minor_version_upgrade = true

  db_name  = "app"
  username = "app"
  port     = 5432

  # AWS generates the password and keeps it in Secrets Manager.
  manage_master_user_password = true

  db_subnet_group_name   = var.networking.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.tier["database"].id]
  publicly_accessible    = false

  # Sandbox only: destroying the stack deletes the data.
  skip_final_snapshot   = true
  copy_tags_to_snapshot = true

  tags = var.tags
}
