resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage = var.allocated_storage_gib
  storage_type      = "gp3"
  storage_encrypted = true

  auto_minor_version_upgrade = true

  db_name  = var.database_name
  username = var.username
  port     = 5432

  # AWS generates the password and keeps it in Secrets Manager.
  manage_master_user_password = true

  db_subnet_group_name   = var.subnet_group_name
  vpc_security_group_ids = [aws_security_group.this.id]
  publicly_accessible    = false

  # Sandbox only: destroying the stack deletes the data.
  skip_final_snapshot   = true
  copy_tags_to_snapshot = true

  tags = merge(var.tags, { Name = var.name })
}

# The calling stack adds the rules. The database never opens connections, so it needs no
# outbound rule.
resource "aws_security_group" "this" {
  name        = "${var.name}-database"
  description = "Database tier: from the API" # Changing this replaces the group
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-database" })
}
