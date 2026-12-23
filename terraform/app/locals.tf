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
  }

  # What each container gets. Kept apart from `services`, so that the load balancer doesn't
  # have to wait for the database.
  environment = {
    api = [
      { name = "PGHOST", value = module.database.address },
      { name = "PGPORT", value = tostring(module.database.port) },
      { name = "PGDATABASE", value = module.database.database_name },
      { name = "PGUSER", value = module.database.username },
    ]
  }

  secrets = {
    api = [
      { name = "PGPASSWORD", valueFrom = "${module.database.secret_arn}:password::" },
    ]
  }
}
