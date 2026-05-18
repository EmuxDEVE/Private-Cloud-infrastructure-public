ARG VERSION=4.39.14
FROM authelia/authelia:${VERSION}

# TODO[VCC-005]: Add a new entrypoint for authelia and use it to replace the original

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Set the new entrypoint
ENTRYPOINT ["/entrypoint.sh"]

# Default command if none is provided
CMD ["authelia", "--config", "/config/configuration.yml"]