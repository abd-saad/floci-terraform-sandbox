# Tests the bucket's design rules against a mocked AWS. Doesn't need floci.

mock_provider "aws" {
  # Known values, so the tests can check what belongs to the bucket.
  override_during = plan

  override_resource {
    target = aws_s3_bucket.this
    values = {
      id  = "files-id"
      arn = "arn:aws:s3:::files"
    }
  }
}

variables {
  name            = "files"
  allowed_origins = ["https://app.example.com", "http://localhost:8080"]
  tags            = { Team = "test" }
}

run "bucket" {
  command = plan

  # Changing the name replaces the bucket and loses its files.
  assert {
    condition     = aws_s3_bucket.this.bucket == "files"
    error_message = "The bucket must keep its name."
  }

  assert {
    condition     = aws_s3_bucket.this.force_destroy == true
    error_message = "Destroying the sandbox must work while the bucket holds files."
  }

  assert {
    condition     = aws_s3_bucket.this.tags == tomap({ Team = "test", Name = "files" })
    error_message = "The bucket needs the caller's tags and a Name."
  }

  assert {
    condition = alltrue([
      for bucket in [
        aws_s3_bucket_public_access_block.this.bucket,
        aws_s3_bucket_server_side_encryption_configuration.this.bucket,
        aws_s3_bucket_versioning.this.bucket,
        aws_s3_bucket_cors_configuration.this.bucket,
        aws_s3_bucket_lifecycle_configuration.this.bucket,
      ] : bucket == "files-id"
    ])
    error_message = "Every setting must belong to this bucket."
  }
}

run "protection" {
  command = plan

  assert {
    condition = (
      aws_s3_bucket_public_access_block.this.block_public_acls == true &&
      aws_s3_bucket_public_access_block.this.block_public_policy == true &&
      aws_s3_bucket_public_access_block.this.ignore_public_acls == true &&
      aws_s3_bucket_public_access_block.this.restrict_public_buckets == true
    )
    error_message = "All public access must be blocked."
  }

  assert {
    condition = (
      one(one(aws_s3_bucket_server_side_encryption_configuration.this.rule).apply_server_side_encryption_by_default).sse_algorithm == "AES256"
    )
    error_message = "Files must be encrypted with keys that S3 manages."
  }

  assert {
    condition     = one(aws_s3_bucket_versioning.this.versioning_configuration).status == "Enabled"
    error_message = "Versioning must be on."
  }
}

run "browser_access" {
  command = plan

  assert {
    condition = (
      one(aws_s3_bucket_cors_configuration.this.cors_rule).allowed_origins ==
      toset(["https://app.example.com", "http://localhost:8080"])
    )
    error_message = "Only the caller's origins may use the bucket from a browser."
  }

  assert {
    condition     = one(aws_s3_bucket_cors_configuration.this.cors_rule).allowed_methods == toset(["GET", "PUT"])
    error_message = "Browsers may only download and upload."
  }

  assert {
    condition     = one(aws_s3_bucket_cors_configuration.this.cors_rule).allowed_headers == toset(["*"])
    error_message = "Browsers must be allowed to send headers such as Content-Type."
  }
}

run "clean_up" {
  command = plan

  assert {
    condition     = one(aws_s3_bucket_lifecycle_configuration.this.rule).status == "Enabled"
    error_message = "The clean-up must be on."
  }

  assert {
    condition = (
      one(one(aws_s3_bucket_lifecycle_configuration.this.rule).noncurrent_version_expiration).noncurrent_days == 30
    )
    error_message = "Old versions must expire after 30 days."
  }

  assert {
    condition = (
      one(one(aws_s3_bucket_lifecycle_configuration.this.rule).expiration).expired_object_delete_marker == true
    )
    error_message = "Leftover delete markers must be removed."
  }

  assert {
    condition = (
      one(one(aws_s3_bucket_lifecycle_configuration.this.rule).abort_incomplete_multipart_upload).days_after_initiation == 7
    )
    error_message = "Unfinished uploads must be aborted after 7 days."
  }
}

run "outputs" {
  command = plan

  assert {
    condition     = output.name == "files" && output.arn == "arn:aws:s3:::files"
    error_message = "The outputs must describe the bucket."
  }
}

run "rejects_invalid_name" {
  command = plan

  variables {
    name = "My_Files"
  }

  expect_failures = [var.name]
}

run "rejects_short_name" {
  command = plan

  variables {
    name = "ab"
  }

  expect_failures = [var.name]
}

run "rejects_long_name" {
  command = plan

  variables {
    # 64 characters, one more than S3 allows.
    name = "a234567890123456789012345678901234567890123456789012345678901234"
  }

  expect_failures = [var.name]
}

run "rejects_no_origins" {
  command = plan

  variables {
    allowed_origins = []
  }

  expect_failures = [var.allowed_origins]
}

run "rejects_any_origin" {
  command = plan

  variables {
    # The good origin must not hide the bad one.
    allowed_origins = ["https://app.example.com", "*"]
  }

  expect_failures = [var.allowed_origins]
}

run "rejects_wildcard_host" {
  command = plan

  variables {
    allowed_origins = ["https://*.example.com"]
  }

  expect_failures = [var.allowed_origins]
}

run "rejects_origin_with_path" {
  command = plan

  variables {
    allowed_origins = ["https://app.example.com/"]
  }

  expect_failures = [var.allowed_origins]
}

run "rejects_origin_without_scheme" {
  command = plan

  variables {
    allowed_origins = ["app.example.com"]
  }

  expect_failures = [var.allowed_origins]
}
