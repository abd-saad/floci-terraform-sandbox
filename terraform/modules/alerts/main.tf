# Whatever wants to raise an alert publishes it here.
resource "aws_sns_topic" "this" {
  # checkov:skip=CKV_AWS_26:With the key AWS manages, CloudWatch alarms can't publish. Alerts hold no secrets
  name = var.name

  tags = merge(var.tags, { Name = var.name })
}

# Keeps the alerts until someone reads them.
resource "aws_sqs_queue" "this" {
  name                      = var.name
  message_retention_seconds = 14 * 24 * 60 * 60 # 14 days, the most SQS allows
  sqs_managed_sse_enabled   = true

  tags = merge(var.tags, { Name = var.name })
}

# Written here rather than in an aws_iam_policy_document, because its result would be unknown
# in the tests.
resource "aws_sqs_queue_policy" "this" {
  queue_url = aws_sqs_queue.this.url

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "sns.amazonaws.com" }
      Action    = "sqs:SendMessage"
      Resource  = aws_sqs_queue.this.arn
      Condition = { ArnEquals = { "aws:SourceArn" = aws_sns_topic.this.arn } }
    }]
  })
}

resource "aws_sns_topic_subscription" "queue" {
  topic_arn = aws_sns_topic.this.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.this.arn

  # Only the alert itself, without SNS's wrapper around it.
  raw_message_delivery = true

  # Without the policy, SQS refuses the alerts.
  depends_on = [aws_sqs_queue_policy.this]
}
