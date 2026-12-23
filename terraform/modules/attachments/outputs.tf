# The outputs wait for the public access block and the encryption, so nobody stores files
# before the bucket is locked down.

output "name" {
  description = "Name of the bucket"
  value       = aws_s3_bucket.this.bucket
  depends_on = [
    aws_s3_bucket_public_access_block.this,
    aws_s3_bucket_server_side_encryption_configuration.this,
  ]
}

output "arn" {
  description = "ARN of the bucket, for IAM policies"
  value       = aws_s3_bucket.this.arn
  depends_on = [
    aws_s3_bucket_public_access_block.this,
    aws_s3_bucket_server_side_encryption_configuration.this,
  ]
}

output "allowed_origins" {
  description = "Origins whose web pages may upload and download files"
  value       = one(aws_s3_bucket_cors_configuration.this.cors_rule).allowed_origins
}
