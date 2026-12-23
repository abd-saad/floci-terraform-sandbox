environment = "dev"

# compose.yaml publishes this port, so change both together.
listener_port = 8080

# Choose this before the first apply. Image tags don't include it, so changing it later
# wouldn't rebuild the images.
cpu_architecture = "ARM64"

service_desired_count = 1
service_cpu           = 256
service_memory        = 512
log_retention_days    = 7

database_engine_version    = "16"
database_instance_class    = "db.t4g.micro"
database_allocated_storage = 20
