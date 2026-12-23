# Tests the module against a mocked AWS. Doesn't need floci.

mock_provider "aws" {
  # Known values, so the tests can check what each resource points at.
  override_during = plan

  override_resource {
    target = aws_sns_topic.this
    values = { arn = "arn:aws:sns:us-east-1:000000000000:app-alerts" }
  }

  override_resource {
    target = aws_sqs_queue.this
    values = {
      arn = "arn:aws:sqs:us-east-1:000000000000:app-alerts"
      url = "https://sqs.test/app-alerts"
    }
  }
}

variables {
  name = "app-alerts"
  tags = { Team = "test" }
}

run "delivery" {
  command = plan

  assert {
    condition = (
      aws_sns_topic_subscription.queue.topic_arn == "arn:aws:sns:us-east-1:000000000000:app-alerts" &&
      aws_sns_topic_subscription.queue.protocol == "sqs" &&
      aws_sns_topic_subscription.queue.endpoint == "arn:aws:sqs:us-east-1:000000000000:app-alerts" &&
      aws_sns_topic_subscription.queue.raw_message_delivery == true
    )
    error_message = "The queue must get every alert from the topic, without SNS's wrapper."
  }

  assert {
    condition = (
      output.topic_arn == "arn:aws:sns:us-east-1:000000000000:app-alerts" &&
      output.queue_url == "https://sqs.test/app-alerts"
    )
    error_message = "The outputs must lead to the topic and its queue."
  }
}

run "queue" {
  command = plan

  assert {
    condition     = aws_sqs_queue.this.sqs_managed_sse_enabled == true && aws_sqs_queue.this.message_retention_seconds == 1209600
    error_message = "The queue must be encrypted and keep alerts for 14 days."
  }

  assert {
    condition = jsondecode(aws_sqs_queue_policy.this.policy).Statement == [{
      Effect    = "Allow"
      Principal = { Service = "sns.amazonaws.com" }
      Action    = "sqs:SendMessage"
      Resource  = "arn:aws:sqs:us-east-1:000000000000:app-alerts"
      Condition = { ArnEquals = { "aws:SourceArn" = "arn:aws:sns:us-east-1:000000000000:app-alerts" } }
    }]
    error_message = "Only this topic may add alerts to the queue."
  }

  assert {
    condition     = aws_sqs_queue_policy.this.queue_url == "https://sqs.test/app-alerts"
    error_message = "The policy belongs on the alerts queue."
  }
}

run "tags" {
  command = plan

  assert {
    condition = (
      aws_sns_topic.this.tags == tomap({ Team = "test", Name = "app-alerts" }) &&
      aws_sqs_queue.this.tags == tomap({ Team = "test", Name = "app-alerts" })
    )
    error_message = "Every resource needs the caller's tags and a Name."
  }
}

run "rejects_invalid_name" {
  command = plan

  variables {
    name = "App_Alerts"
  }

  expect_failures = [var.name]
}
