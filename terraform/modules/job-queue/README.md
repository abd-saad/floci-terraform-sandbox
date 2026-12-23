# job-queue module

A queue for background jobs, with a second queue for jobs that keep failing.

> **Warning:** destroying this module, or changing `name`, deletes both queues and every job
> in them. Read the plan before you apply it.

It creates:

- an encrypted SQS queue for the jobs, with long polling
- an encrypted dead-letter queue, which keeps failed jobs for up to 14 days
- a redrive policy, which moves a job to the dead-letter queue after `max_receive_count`
  failed tries
- a policy that lets only this queue use the dead-letter queue
- an alarm that goes off when the dead-letter queue isn't empty

A try fails when the worker doesn't delete the job within `visibility_timeout_seconds`. SQS
then hands the job out again. It can also deliver a job twice, so doing a job twice must be
harmless.

SQS counts the 14 days from when the job was first sent, not from when it was moved.

## What it expects from the caller

- IAM permissions for whoever sends jobs (`sqs:SendMessage`) and for the worker
  (`sqs:ReceiveMessage` and `sqs:DeleteMessage`)
- a worker that deletes a job only once it is done
- an SNS topic for the alarm, such as the one from the [alerts](../alerts/README.md) module.
  The alarm tells it once, and not again until the dead-letter queue has been empty

## Usage

```hcl
module "job_queue" {
  source = "../modules/job-queue"

  name                       = "app-jobs"
  visibility_timeout_seconds = 60
  max_receive_count          = 3
  alarm_topic_arn            = module.alerts.topic_arn
}

data "aws_iam_policy_document" "send_job" {
  statement {
    actions   = ["sqs:SendMessage"]
    resources = [module.job_queue.arn]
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
| <a name="input_alarm_topic_arn"></a> [alarm\_topic\_arn](#input\_alarm\_topic\_arn) | ARN of the SNS topic to tell when a job ends up on the dead-letter queue | `string` | n/a | yes |
| <a name="input_max_receive_count"></a> [max\_receive\_count](#input\_max\_receive\_count) | Number of tries a job gets before SQS moves it to the dead-letter queue | `number` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the queue, also used to name its dead-letter queue. Changing it replaces both | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for every resource | `map(string)` | `{}` | no |
| <a name="input_visibility_timeout_seconds"></a> [visibility\_timeout\_seconds](#input\_visibility\_timeout\_seconds) | Seconds a worker has to finish a job before SQS hands it out again. Make it longer than the slowest job | `number` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the queue, for IAM policies |
| <a name="output_dead_letter_alarm_name"></a> [dead\_letter\_alarm\_name](#output\_dead\_letter\_alarm\_name) | Name of the alarm that watches the dead-letter queue |
| <a name="output_dead_letter_arn"></a> [dead\_letter\_arn](#output\_dead\_letter\_arn) | ARN of the dead-letter queue |
| <a name="output_dead_letter_name"></a> [dead\_letter\_name](#output\_dead\_letter\_name) | Name of the dead-letter queue |
| <a name="output_dead_letter_url"></a> [dead\_letter\_url](#output\_dead\_letter\_url) | URL of the dead-letter queue |
| <a name="output_name"></a> [name](#output\_name) | Name of the queue |
| <a name="output_url"></a> [url](#output\_url) | URL of the queue, for sending and receiving jobs |
<!-- END_TF_DOCS -->
