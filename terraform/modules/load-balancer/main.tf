# The rules for who may connect live in the calling stack, next to those of the other tiers.
resource "aws_security_group" "this" {
  name        = "${var.name}-alb"
  description = "Load balancer: public HTTP"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-alb" })
}

resource "aws_lb" "this" {
  # checkov:skip=CKV2_AWS_20:It does redirect to HTTPS, but the rule only knows ports 80 and 443
  name                       = var.name
  load_balancer_type         = "application"
  subnets                    = var.subnet_ids
  security_groups            = [aws_security_group.this.id]
  drop_invalid_header_fields = true
  tags                       = merge(var.tags, { Name = var.name })
}

resource "aws_lb_target_group" "service" {
  for_each = var.services

  name                 = "${var.name}-${each.key}"
  port                 = each.value.port
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.vpc_id
  deregistration_delay = 5

  health_check {
    path                = each.value.health_path
    interval            = 5
    timeout             = 3
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = merge(var.tags, { Name = "${var.name}-${each.key}" })
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = var.https_port
  protocol          = "HTTPS"
  certificate_arn   = var.certificate_arn
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06" # TLS 1.2 and 1.3 only

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.service[var.default_service].arn
  }

  tags = merge(var.tags, { Name = "${var.name}-https" })
}

# Only sends browsers on to HTTPS.
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = var.http_port
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      protocol = "HTTPS"
      port     = aws_lb_listener.https.port

      # Temporary. Browsers remember a permanent redirect, also for the next app that uses
      # this port on localhost.
      status_code = "HTTP_302"
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-http" })
}

resource "aws_lb_listener_rule" "service" {
  for_each = { for name, service in var.services : name => service if length(service.path_patterns) > 0 }

  listener_arn = aws_lb_listener.https.arn
  priority     = each.value.priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.service[each.key].arn
  }

  condition {
    path_pattern {
      values = each.value.path_patterns
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-${each.key}" })
}
