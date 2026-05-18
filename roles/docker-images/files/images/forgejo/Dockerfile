ARG VERSION=1.21
FROM codeberg.org/forgejo/forgejo:${VERSION}

# TODO[VCC-007]: Add a new entrypoint for forgejo and use it to replace the original

# Install dependencies required by the custom entrypoint
# - sudo: required to run forgejo CLI commands as the 'git' user
# - curl: required to check Authelia health status
# - netcat-openbsd: required to check Postgres port availability
USER root
RUN apk add --no-cache sudo curl netcat-openbsd ca-certificates

# Copy the custom entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Switch back to the default user implies we handle permission in entrypoint or run as root then drop
# However, for the entrypoint to run `update-ca-certificates` and `chown`, it needs root initially.
# The container usually starts as root and drops privileges via S6 or su-exec.
ENTRYPOINT ["/entrypoint.sh"]