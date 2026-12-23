# checkov:skip=CKV_DOCKER_3:nginx starts as root, then runs its workers as `nginx`
FROM nginx:1.28-alpine
COPY index.html /usr/share/nginx/html/index.html
