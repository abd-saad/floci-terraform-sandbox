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
