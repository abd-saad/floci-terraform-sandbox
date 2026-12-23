resource "aws_sqs_queue" "this" {
  name                       = var.name
  visibility_timeout_seconds = var.visibility_timeout_seconds
  sqs_managed_sse_enabled    = true

  # Long polling: a worker's request waits for a job instead of coming back empty.
  receive_wait_time_seconds = 20

  tags = merge(var.tags, { Name = var.name })
}

# Jobs that failed too often end up here, for a person to look at.
resource "aws_sqs_queue" "dead_letter" {
  name                      = "${var.name}-dead-letter"
  message_retention_seconds = 14 * 24 * 60 * 60 # 14 days, the most SQS allows
  sqs_managed_sse_enabled   = true

  tags = merge(var.tags, { Name = "${var.name}-dead-letter" })
}

resource "aws_sqs_queue_redrive_policy" "this" {
  queue_url = aws_sqs_queue.this.url

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letter.arn
    maxReceiveCount     = var.max_receive_count
  })
}

# No other queue may send its failed jobs here.
resource "aws_sqs_queue_redrive_allow_policy" "dead_letter" {
  queue_url = aws_sqs_queue.dead_letter.url

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.this.arn]
  })
}

# Goes back to normal once the dead-letter queue is empty again.
resource "aws_cloudwatch_metric_alarm" "dead_letter" {
  alarm_name          = aws_sqs_queue.dead_letter.name
  alarm_description   = "Jobs keep failing. Look at the dead-letter queue and the worker's logs."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = aws_sqs_queue.dead_letter.name }
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  period              = 60
  evaluation_periods  = 1
  alarm_actions       = [var.alarm_topic_arn]

  # SQS sends no numbers for a queue that nobody has used for a while.
  treat_missing_data = "notBreaching"

  tags = merge(var.tags, { Name = aws_sqs_queue.dead_letter.name })
}
