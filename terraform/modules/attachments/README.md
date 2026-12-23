# attachments module

A private place for files that browsers upload and download directly, through short-lived
presigned links.

> **Warning:** destroying this module, or changing `name`, deletes the bucket and every file
> in it, old versions included. Read the plan before you apply it.

It creates:

- an S3 bucket with all public access blocked and encryption with keys that S3 manages
- versioning, so a replaced or deleted file can be restored for 30 days
- a CORS rule, which lets only the web pages of `allowed_origins` download (`GET`) and
  upload (`PUT`) files
- a lifecycle rule, which removes old versions after 30 days, delete markers that have no
  versions left, and uploads in parts that weren't finished within 7 days

Deleting a file hides it at once, but its data stays in the bucket as an old version until
the 30 days are over.

CORS only tells browsers which pages may read the answers. What protects the files is that
every request needs a signature.

## What it expects from the caller

- IAM permissions on the files, `<arn>/*`, for whoever signs the links: `s3:GetObject` and
  `s3:PutObject`, plus `s3:DeleteObject` to delete files. A link can do no more than the
  role that signed it
- links that expire soon. Anyone who has a link can use it until then
- on real AWS, a bucket policy that denies requests without TLS (`aws:SecureTransport`).
  The module leaves it out because floci uses plain HTTP, so the policy could block every
  request

## Usage

```hcl
module "attachments" {
  source = "../modules/attachments"

  name            = "app-attachments"
  allowed_origins = ["http://localhost:8080"]
}

data "aws_iam_policy_document" "attachments" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${module.attachments.arn}/*"]
  }
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_allowed_origins"></a> [allowed\_origins](#input\_allowed\_origins) | Origins whose web pages may upload and download files, such as https://app.example.com or http://localhost:8080 | `list(string)` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the bucket. On real AWS, no other account may use the same name. Changing it replaces the bucket | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the bucket | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allowed_origins"></a> [allowed\_origins](#output\_allowed\_origins) | Origins whose web pages may upload and download files |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the bucket, for IAM policies |
| <a name="output_name"></a> [name](#output\_name) | Name of the bucket |
<!-- END_TF_DOCS -->
