#!/usr/bin/env bash
# Builds and pushes one image, unless ECR already has it. Called by
# terraform/app/images.tf, which sets IMAGE, CONTEXT, USERNAME and PASSWORD.
set -euo pipefail

# Talk to ECR through a throwaway Docker config. Writing the login to it directly,
# rather than using `docker login`, keeps it out of the macOS keychain.
ecr_config=$(mktemp -d)
trap 'rm -rf "$ecr_config"' EXIT
auth=$(printf '%s:%s' "$USERNAME" "$PASSWORD" | base64 | tr -d '\n')
printf '{"auths":{"%s":{"auth":"%s"}}}' "${IMAGE%%/*}" "$auth" >"$ecr_config/config.json"
docker_host=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}

ecr() {
  DOCKER_HOST=$docker_host DOCKER_CONFIG=$ecr_config docker "$@"
}

# Tags are a hash of the source, so an existing tag is already the right image.
if ecr manifest inspect --insecure "$IMAGE" >/dev/null 2>&1; then
  echo "Already in ECR: $IMAGE"
  exit 0
fi

docker build --quiet --load --platform linux/arm64 --tag "$IMAGE" "$CONTEXT"
ecr push --quiet "$IMAGE"
