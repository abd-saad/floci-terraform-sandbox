output "topic_arn" {
  description = "ARN of the topic, for whatever raises alerts"
  value       = aws_sns_topic.this.arn

  # An alert sent before the queue is subscribed would be lost.
  depends_on = [aws_sns_topic_subscription.queue]
}

output "queue_url" {
  description = "URL of the queue that keeps the alerts"
  value       = aws_sqs_queue.this.url
}
