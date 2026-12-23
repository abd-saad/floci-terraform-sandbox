# alerts module

One place to send alerts to, and a queue that keeps them until someone reads them.

It creates:

- an SNS topic, which alarms publish to
- an encrypted SQS queue that gets every alert, and keeps it for 14 days
- a policy that lets only this topic add to the queue

The queue is there because floci's docs don't say whether it sends email. On real AWS, also
subscribe an email address or a chat tool to the topic. Nobody watches a queue.

The topic isn't encrypted with a key of its own. CloudWatch can't publish to a topic that uses
the key AWS manages, so on real AWS you would need to create one that lets it.

## Usage

```hcl
module "alerts" {
  source = "../modules/alerts"

  name = "app-alerts"
}
```

Pass `module.alerts.topic_arn` to whatever raises alerts, such as the
[job-queue](../job-queue/README.md) module.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_name"></a> [name](#input\_name) | Name of the topic and its queue. Changing it replaces both | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_queue_url"></a> [queue\_url](#output\_queue\_url) | URL of the queue that keeps the alerts |
| <a name="output_topic_arn"></a> [topic\_arn](#output\_topic\_arn) | ARN of the topic, for whatever raises alerts |
<!-- END_TF_DOCS -->
