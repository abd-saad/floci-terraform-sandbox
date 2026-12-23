resource "aws_s3_bucket" "this" {
  bucket = var.name

  # Without this, a bucket that has ever held a file can't be destroyed.
  force_destroy = true

  tags = merge(var.tags, { Name = var.name })
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Keeps replaced and deleted files for a while, so a mistake can be undone.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Lets the web pages of these origins use presigned links. The link itself decides what
# the browser may do.
resource "aws_s3_bucket_cors_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  cors_rule {
    allowed_origins = var.allowed_origins
    allowed_methods = ["GET", "PUT"]

    # Browsers ask before they send headers such as Content-Type with an upload.
    allowed_headers = ["*"]
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "clean-up"
    status = "Enabled"

    # Empty, so the rule covers every file.
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    # Once the old versions of a deleted file are gone, remove its delete marker too.
    expiration {
      expired_object_delete_marker = true
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Rules about old versions need versioning to be on first.
  depends_on = [aws_s3_bucket_versioning.this]
}
