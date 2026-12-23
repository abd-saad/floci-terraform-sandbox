# The outputs of the main queue wait for its redrive policy, so nobody uses the queue
# before failed jobs have somewhere to go.

output "url" {
  description = "URL of the queue, for sending and receiving jobs"
  value       = aws_sqs_queue.this.url
  depends_on  = [aws_sqs_queue_redrive_policy.this]
}

output "arn" {
  description = "ARN of the queue, for IAM policies"
  value       = aws_sqs_queue.this.arn
  depends_on  = [aws_sqs_queue_redrive_policy.this]
}

output "name" {
  description = "Name of the queue"
  value       = aws_sqs_queue.this.name
  depends_on  = [aws_sqs_queue_redrive_policy.this]
}

output "dead_letter_url" {
  description = "URL of the dead-letter queue"
  value       = aws_sqs_queue.dead_letter.url
}

output "dead_letter_arn" {
  description = "ARN of the dead-letter queue"
  value       = aws_sqs_queue.dead_letter.arn
}

output "dead_letter_name" {
  description = "Name of the dead-letter queue"
  value       = aws_sqs_queue.dead_letter.name
}

output "dead_letter_alarm_name" {
  description = "Name of the alarm that watches the dead-letter queue"
  value       = aws_cloudwatch_metric_alarm.dead_letter.alarm_name
}
