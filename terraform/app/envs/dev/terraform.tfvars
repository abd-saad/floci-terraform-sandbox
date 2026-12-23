environment = "dev"

# Choose this before the first apply. Image tags don't include it, so changing it later
# wouldn't rebuild the images.
cpu_architecture = "ARM64"

service_desired_count = 1

database_instance_class        = "db.t4g.micro"
database_allocated_storage_gib = 20
