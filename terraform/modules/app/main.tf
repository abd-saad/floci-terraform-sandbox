locals {
  database_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn

  services = {
    web = {
      port        = 80
      health_path = "/"
      environment = []
      secrets     = []
    }

    api = {
      port        = 8000
      health_path = "/health"
      environment = [
        { name = "PGHOST", value = aws_db_instance.this.address },
        { name = "PGPORT", value = tostring(aws_db_instance.this.port) },
        { name = "PGDATABASE", value = aws_db_instance.this.db_name },
        { name = "PGUSER", value = aws_db_instance.this.username },
      ]
      secrets = [
        { name = "PGPASSWORD", valueFrom = "${local.database_secret_arn}:password::" },
      ]
    }
  }
}
