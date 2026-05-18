#!/bin/sh
set -eu

update-ca-certificates

forgejo_cli() { sudo -u git forgejo --config /data/gitea/conf/app.ini "$@"; }

echo "Waiting for database connection at db:5432..."
while ! nc -w 1 db 5432 < /dev/null > /dev/null 2>&1; do
    echo "Database is not ready yet. Retrying in 2 seconds..."
    sleep 2
done
echo "Database is ready."

mkdir -p /data/queues
mkdir -p /data/git/.ssh

chown -R git:git /data/gitea
chown -R git:git /data/queues
chown -R git:git /data/git

# Lock-based initialization (migrate + admin only)
LOCKDIR="/data/forgejo-init.lock"
if mkdir "$LOCKDIR" 2>/dev/null; then
    echo "Lock acquired. I am the leader instance."

    echo "Initialize/Migrate forgejo database..."
    forgejo_cli migrate

    echo "Checking Admin user..."
    if ! forgejo_cli admin user list | grep -q "${FORGEJO_ADMIN_NAME}"; then
        echo "Creating admin user ${FORGEJO_ADMIN_NAME}..."
        forgejo_cli admin user create \
            --username "${FORGEJO_ADMIN_NAME}" \
            --password "${FORGEJO_ADMIN_PASSWORD}" \
            --email "${FORGEJO_ADMIN_EMAIL}" \
            --admin
    else
        echo "Admin user already exists. Skipping."
    fi

    echo "Initialization complete. Releasing lock."
    rmdir "$LOCKDIR"
else
    echo "Lock exists. Waiting for the leader to finish initialization..."
    while [ -d "$LOCKDIR" ]; do
        sleep 2
    done
    echo "Lock released. Proceeding."
fi
# OIDC setup - all replicas try with retries (handles timing + cross-node issues)
echo "Waiting for Authelia at http://authelia:9091/api/health..."
until curl -fsS "http://authelia:9091/api/health" > /dev/null; do
    echo "Authelia is not ready yet. Retrying in 5 seconds..."
    sleep 5
done
echo "Authelia is up."

echo "Checking OIDC configuration..."
if ! forgejo_cli admin auth list | grep -q "authelia"; then
    echo "Configuring Authelia OIDC (with retries)..."
    for i in $(seq 1 12); do
        # Check if another replica configured it while we were waiting
        if forgejo_cli admin auth list | grep -q "authelia"; then
            echo "OIDC was configured by another replica."
            break
        fi
        if forgejo_cli admin auth add-oauth \
            --name "authelia" \
            --provider "openidConnect" \
            --key "${OIDC_CLIENT_ID}" \
            --secret "${OIDC_CLIENT_SECRET}" \
            --auto-discover-url "https://auth.vcc.local/.well-known/openid-configuration" 2>/dev/null; then
            echo "OIDC configured successfully."
            break
        fi
        echo "OIDC setup attempt $i/12 failed. Retrying in 10 seconds..."
        sleep 10
    done
else
    echo "OIDC provider already configured. Skipping."
fi

echo "Starting Forgejo..."
exec sudo -u git /usr/local/bin/forgejo web --config /data/gitea/conf/app.ini