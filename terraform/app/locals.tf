locals {
  name          = "app"
  networking    = data.terraform_remote_state.networking.outputs
  listener_port = 8080 # compose.yaml publishes this port, so change both together

  service_cpu_units  = 256
  service_memory_mib = 512

  services = {
    web = {
      port                       = 80
      health_path                = "/"
      security_group_description = "Web tier: from the load balancer"
      purpose                    = "Web page"
    }

    api = {
      port                       = 8000
      health_path                = "/health"
      path_patterns              = ["/items", "/items/*"]
      priority                   = 10
      security_group_description = "API tier: from the load balancer"
      purpose                    = "Items API"
    }

    # Takes jobs from the queue. No port, so nothing can connect to it.
    worker = {
      security_group_description = "Worker: accepts no connections"
      purpose                    = "Finishes new items"
    }
  }

  # Services that take requests through the load balancer.
  web_services = { for name, service in local.services : name => service if can(service.port) }

  # What the containers that use the database need.
  database_environment = [
    { name = "PGHOST", value = module.database.address },
    { name = "PGPORT", value = tostring(module.database.port) },
    { name = "PGDATABASE", value = module.database.database_name },
    { name = "PGUSER", value = module.database.username },
  ]

  database_secrets = [
    { name = "PGPASSWORD", valueFrom = "${module.database.secret_arn}:password::" },
  ]

  queue_environment = [
    { name = "QUEUE_URL", value = module.job_queue.url },
  ]

  # What each container gets. Kept apart from `services`, so that the load balancer doesn't
  # have to wait for the database.
  environment = {
    api    = concat(local.database_environment, local.queue_environment)
    worker = concat(local.database_environment, local.queue_environment)
  }

  secrets = {
    api    = local.database_secrets
    worker = local.database_secrets
  }
}
