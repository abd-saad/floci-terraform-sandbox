# Tests the load balancer's design rules against a mocked AWS. Doesn't need floci.

mock_provider "aws" {
  # Known IDs, so the tests can check what each resource points at.
  override_during = plan

  override_resource {
    target = aws_security_group.this
    values = { id = "sg-alb" }
  }

  override_resource {
    target = aws_lb_target_group.service["web"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-web/0000000000000001" }
  }

  override_resource {
    target = aws_lb_target_group.service["api"]
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/app-api/0000000000000002" }
  }

  override_resource {
    target = aws_lb.this
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:loadbalancer/app/app/0000000000000003" }
  }

  override_resource {
    target = aws_lb_listener.http
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:listener/app/app/0000000000000003/0000000000000005" }
  }

  override_resource {
    target = aws_lb_listener.https
    values = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:listener/app/app/0000000000000003/0000000000000004" }
  }
}

variables {
  name            = "app"
  vpc_id          = "vpc-test"
  subnet_ids      = ["subnet-public-a", "subnet-public-b"]
  https_port      = 8443
  http_port       = 8080
  certificate_arn = "arn:aws:acm:us-east-1:000000000000:certificate/test"
  default_service = "web"
  tags            = { Team = "test" }

  services = {
    web = {
      port        = 80
      health_path = "/"
    }

    api = {
      port          = 8000
      health_path   = "/health"
      path_patterns = ["/items", "/items/*"]
      priority      = 10
    }
  }
}

run "placement" {
  command = plan

  assert {
    condition     = aws_lb.this.subnets == toset(["subnet-public-a", "subnet-public-b"])
    error_message = "The load balancer belongs in the given subnets."
  }

  assert {
    condition     = aws_lb.this.security_groups == toset(["sg-alb"])
    error_message = "The load balancer must use only its own security group."
  }
}

# AWS can't change a name or a group's description in place, so a change here would
# replace the live resource.
run "names" {
  command = plan

  assert {
    condition = (
      aws_security_group.this.name == "app-alb" &&
      aws_security_group.this.description == "Load balancer: public HTTP" &&
      aws_security_group.this.tags == tomap({ Name = "app-alb", Team = "test" })
    )
    error_message = "The security group must keep its name, description and tags."
  }

  assert {
    condition     = aws_lb.this.name == "app"
    error_message = "The load balancer must be named after the app."
  }

  assert {
    condition = {
      for name, group in aws_lb_target_group.service :
      name => "${group.name} on ${group.port}${group.health_check[0].path}"
      } == {
      web = "app-web on 80/"
      api = "app-api on 8000/health"
    }
    error_message = "Each service needs its own target group, with its own port and health check."
  }
}

run "routing" {
  command = plan

  assert {
    condition     = keys(aws_lb_listener_rule.service) == ["api"]
    error_message = "Only services with path patterns get a rule."
  }

  assert {
    condition = toset(flatten([
      for condition in aws_lb_listener_rule.service["api"].condition : [
        for pattern in condition.path_pattern : tolist(pattern.values)
      ]
    ])) == toset(["/items", "/items/*"])
    error_message = "Only /items and /items/* should match the API rule."
  }

  assert {
    condition     = aws_lb_listener_rule.service["api"].priority == 10
    error_message = "The rule must use the service's priority."
  }

  assert {
    condition     = endswith(aws_lb_listener_rule.service["api"].action[0].target_group_arn, "targetgroup/app-api/0000000000000002")
    error_message = "The /items paths must go to the API."
  }

  assert {
    condition     = endswith(aws_lb_listener.https.default_action[0].target_group_arn, "targetgroup/app-web/0000000000000001")
    error_message = "Everything else must go to the web page."
  }
}

run "https" {
  command = plan

  assert {
    condition = (
      aws_lb_listener.https.protocol == "HTTPS" &&
      aws_lb_listener.https.port == 8443 &&
      aws_lb_listener.https.certificate_arn == "arn:aws:acm:us-east-1:000000000000:certificate/test"
    )
    error_message = "The app must be served over HTTPS with the given certificate."
  }

  assert {
    condition     = startswith(aws_lb_listener.https.ssl_policy, "ELBSecurityPolicy-TLS13-1-2-")
    error_message = "HTTPS must refuse versions older than TLS 1.2."
  }

  assert {
    condition     = endswith(aws_lb_listener_rule.service["api"].listener_arn, "listener/app/app/0000000000000003/0000000000000004")
    error_message = "The rules belong on the HTTPS listener."
  }

  assert {
    condition = (
      aws_lb_listener.http.port == 8080 &&
      aws_lb_listener.http.default_action[0].type == "redirect" &&
      aws_lb_listener.http.default_action[0].redirect[0].protocol == "HTTPS" &&
      aws_lb_listener.http.default_action[0].redirect[0].port == "8443" &&
      aws_lb_listener.http.default_action[0].redirect[0].status_code == "HTTP_302"
    )
    error_message = "HTTP must only redirect to HTTPS, and temporarily."
  }
}

run "outputs" {
  command = plan

  assert {
    condition     = output.security_group_id == "sg-alb" && output.https_port == 8443 && output.http_port == 8080
    error_message = "Callers need the security group and ports to write their connection rules."
  }

  assert {
    condition     = output.subnet_ids == toset(["subnet-public-a", "subnet-public-b"])
    error_message = "The output must list the load balancer's subnets."
  }

  assert {
    condition     = endswith(output.arn, "loadbalancer/app/app/0000000000000003")
    error_message = "The output must be the load balancer's ARN."
  }

  assert {
    condition = (
      endswith(output.target_group_arns["web"], "targetgroup/app-web/0000000000000001") &&
      endswith(output.target_group_arns["api"], "targetgroup/app-api/0000000000000002")
    )
    error_message = "Each service must get the ARN of its own target group."
  }
}

run "rejects_unknown_default_service" {
  command = plan

  variables {
    default_service = "missing"
  }

  expect_failures = [var.default_service]
}

run "rejects_path_patterns_without_priority" {
  command = plan

  variables {
    services = {
      web = { port = 80, health_path = "/" }
      api = { port = 8000, health_path = "/health", path_patterns = ["/items"] }
    }
  }

  expect_failures = [var.services]
}

run "rejects_shared_priority" {
  command = plan

  variables {
    services = {
      web = { port = 80, health_path = "/", path_patterns = ["/home"], priority = 10 }
      api = { port = 8000, health_path = "/health", path_patterns = ["/items"], priority = 10 }
    }
  }

  expect_failures = [var.services]
}

run "rejects_single_subnet" {
  command = plan

  variables {
    subnet_ids = ["subnet-public-a"]
  }

  expect_failures = [var.subnet_ids]
}

run "rejects_shared_port" {
  command = plan

  variables {
    http_port = 8443
  }

  expect_failures = [var.http_port]
}
