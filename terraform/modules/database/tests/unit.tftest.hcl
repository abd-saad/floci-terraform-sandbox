# Tests the database's design rules against a mocked AWS. Doesn't need floci.

mock_provider "aws" {
  # Known values, so the tests can check what points at what.
  override_during = plan

  override_resource {
    target = aws_security_group.this
    values = { id = "sg-database" }
  }

  override_resource {
    target = aws_db_instance.this
    values = {
      address  = "database.internal"
      endpoint = "database.internal:5432"
      master_user_secret = [{
        secret_arn = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database"
      }]
    }
  }
}

variables {
  database_name         = "app"
  username              = "app"
  name                  = "shop"
  vpc_id                = "vpc-test"
  subnet_group_name     = "database"
  engine_version        = "16"
  instance_class        = "db.t4g.micro"
  allocated_storage_gib = 20
  tags                  = { Team = "test" }
}

run "database" {
  command = plan

  assert {
    condition     = aws_db_instance.this.publicly_accessible == false
    error_message = "The database must not be public."
  }

  assert {
    condition     = aws_db_instance.this.db_subnet_group_name == "database"
    error_message = "The database belongs in the database subnets."
  }

  assert {
    condition     = aws_db_instance.this.vpc_security_group_ids == toset(["sg-database"])
    error_message = "The database must use only its own security group."
  }

  assert {
    condition     = aws_db_instance.this.storage_encrypted == true
    error_message = "Database storage must be encrypted."
  }

  assert {
    condition     = aws_db_instance.this.manage_master_user_password == true
    error_message = "AWS must manage the password, so it never appears in the code or state."
  }
}

# These identify the live database and security group. Changing most of them replaces one.
run "identity" {
  command = plan

  assert {
    condition = (
      aws_db_instance.this.identifier == "shop" &&
      aws_db_instance.this.engine == "postgres" &&
      aws_db_instance.this.db_name == "app" &&
      aws_db_instance.this.username == "app"
    )
    error_message = "The database must keep its identifier, engine, database name and username."
  }

  assert {
    condition = (
      aws_security_group.this.name == "shop-database" &&
      aws_security_group.this.description == "Database tier: from the API" &&
      aws_security_group.this.vpc_id == "vpc-test"
    )
    error_message = "The security group must keep its name, description and VPC."
  }

  assert {
    condition = (
      aws_db_instance.this.tags == tomap({ Team = "test" }) &&
      aws_security_group.this.tags == tomap({ Team = "test", Name = "shop-database" })
    )
    error_message = "Both resources need the caller's tags, and only the security group a Name tag."
  }
}

run "outputs" {
  command = plan

  assert {
    condition = (
      output.address == "database.internal" &&
      output.port == 5432 &&
      output.endpoint == "database.internal:5432" &&
      output.database_name == "app" &&
      output.username == "app" &&
      output.security_group_id == "sg-database"
    )
    error_message = "The outputs must describe the database that was created."
  }

  assert {
    condition     = output.secret_arn == "arn:aws:secretsmanager:us-east-1:000000000000:secret:database"
    error_message = "The secret ARN must be the one AWS created for the password."
  }
}

run "rejects_invalid_values" {
  command = plan

  variables {
    name                  = "Shop_1"
    instance_class        = "t4g.micro"
    allocated_storage_gib = 19
    database_name         = "my-app"
    username              = "1app"
  }

  expect_failures = [
    var.name,
    var.instance_class,
    var.allocated_storage_gib,
    var.database_name,
    var.username,
  ]
}
