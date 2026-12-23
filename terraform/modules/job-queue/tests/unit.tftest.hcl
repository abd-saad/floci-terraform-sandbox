# Tests the queues' design rules against a mocked AWS. Doesn't need floci.

mock_provider "aws" {
  # Known values, so the tests can check what points at what.
  override_during = plan

  override_resource {
    target = aws_sqs_queue.this
    values = {
      url = "https://sqs.test/jobs"
      arn = "arn:aws:sqs:us-east-1:000000000000:jobs"
    }
  }

  override_resource {
    target = aws_sqs_queue.dead_letter
    values = {
      url = "https://sqs.test/jobs-dead-letter"
      arn = "arn:aws:sqs:us-east-1:000000000000:jobs-dead-letter"
    }
  }
}

variables {
  name                       = "jobs"
  visibility_timeout_seconds = 60
  max_receive_count          = 3
  alarm_topic_arn            = "arn:aws:sns:us-east-1:000000000000:alerts"
  tags                       = { Team = "test" }
}

run "failed_jobs" {
  command = plan

  assert {
    condition     = aws_sqs_queue_redrive_policy.this.queue_url == "https://sqs.test/jobs"
    error_message = "The redrive policy belongs on the main queue."
  }

  assert {
    condition     = jsondecode(aws_sqs_queue_redrive_policy.this.redrive_policy).deadLetterTargetArn == "arn:aws:sqs:us-east-1:000000000000:jobs-dead-letter"
    error_message = "Failed jobs must go to the dead-letter queue."
  }

  assert {
    condition     = jsondecode(aws_sqs_queue_redrive_policy.this.redrive_policy).maxReceiveCount == 3
    error_message = "A job must get the number of tries the caller asked for."
  }

  assert {
    condition     = aws_sqs_queue_redrive_allow_policy.dead_letter.queue_url == "https://sqs.test/jobs-dead-letter"
    error_message = "The allow policy belongs on the dead-letter queue."
  }

  assert {
    condition = jsondecode(aws_sqs_queue_redrive_allow_policy.dead_letter.redrive_allow_policy) == {
      redrivePermission = "byQueue"
      sourceQueueArns   = ["arn:aws:sqs:us-east-1:000000000000:jobs"]
    }
    error_message = "Only the main queue may use the dead-letter queue."
  }

  assert {
    condition     = aws_sqs_queue.dead_letter.message_retention_seconds == 1209600
    error_message = "The dead-letter queue must keep failed jobs for 14 days."
  }
}

run "alarm" {
  command = plan

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.dead_letter.namespace == "AWS/SQS" &&
      aws_cloudwatch_metric_alarm.dead_letter.metric_name == "ApproximateNumberOfMessagesVisible" &&
      aws_cloudwatch_metric_alarm.dead_letter.dimensions == tomap({ QueueName = "jobs-dead-letter" })
    )
    error_message = "The alarm must watch the dead-letter queue, not the main one."
  }

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.dead_letter.comparison_operator == "GreaterThanThreshold" &&
      aws_cloudwatch_metric_alarm.dead_letter.threshold == 0 &&
      aws_cloudwatch_metric_alarm.dead_letter.evaluation_periods == 1
    )
    error_message = "A single failed job must set off the alarm."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.dead_letter.alarm_actions == toset(["arn:aws:sns:us-east-1:000000000000:alerts"])
    error_message = "The alarm must tell the caller's topic."
  }
}

run "queues" {
  command = plan

  assert {
    condition     = aws_sqs_queue.this.sqs_managed_sse_enabled == true
    error_message = "The main queue must be encrypted."
  }

  assert {
    condition     = aws_sqs_queue.dead_letter.sqs_managed_sse_enabled == true
    error_message = "The dead-letter queue must be encrypted."
  }

  assert {
    condition     = aws_sqs_queue.this.receive_wait_time_seconds == 20
    error_message = "The main queue must use long polling."
  }

  assert {
    condition     = aws_sqs_queue.this.visibility_timeout_seconds == 60
    error_message = "A worker must get the time the caller asked for."
  }

  # Changing a name replaces the queue and loses its jobs.
  assert {
    condition     = aws_sqs_queue.this.name == "jobs" && aws_sqs_queue.dead_letter.name == "jobs-dead-letter"
    error_message = "Both queues must keep their names."
  }

  assert {
    condition = (
      aws_sqs_queue.this.tags == tomap({ Team = "test", Name = "jobs" }) &&
      aws_sqs_queue.dead_letter.tags == tomap({ Team = "test", Name = "jobs-dead-letter" })
    )
    error_message = "Both queues need the caller's tags and a Name."
  }
}

run "outputs" {
  command = plan

  assert {
    condition = (
      output.url == "https://sqs.test/jobs" &&
      output.arn == "arn:aws:sqs:us-east-1:000000000000:jobs" &&
      output.name == "jobs"
    )
    error_message = "The outputs must describe the main queue."
  }

  assert {
    condition = (
      output.dead_letter_url == "https://sqs.test/jobs-dead-letter" &&
      output.dead_letter_arn == "arn:aws:sqs:us-east-1:000000000000:jobs-dead-letter" &&
      output.dead_letter_name == "jobs-dead-letter"
    )
    error_message = "The dead-letter outputs must describe the dead-letter queue."
  }
}

run "rejects_invalid_values" {
  command = plan

  variables {
    name                       = "Jobs_1"
    visibility_timeout_seconds = 0
    max_receive_count          = 0
  }

  expect_failures = [
    var.name,
    var.visibility_timeout_seconds,
    var.max_receive_count,
  ]
}

run "rejects_values_above_the_limits" {
  command = plan

  variables {
    # 69 characters: fine for the queue, too long once "-dead-letter" is added.
    name                       = "a23456789012345678901234567890123456789012345678901234567890123456789"
    visibility_timeout_seconds = 43201
    max_receive_count          = 1001
  }

  expect_failures = [
    var.name,
    var.visibility_timeout_seconds,
    var.max_receive_count,
  ]
}

run "rejects_part_of_a_try" {
  command = plan

  variables {
    max_receive_count = 2.5
  }

  expect_failures = [var.max_receive_count]
}
