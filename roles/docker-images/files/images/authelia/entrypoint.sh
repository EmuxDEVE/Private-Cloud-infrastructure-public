#!/bin/sh
set -eu

CONFIG="/config/configuration.yml"
SECRET_FILE="/run/secrets/jwks_key"
MARKER_FILE="/config/.authelia-configured"

DB_HOST="${AUTHELIA_STORAGE_POSTGRES_HOST:-db}"
DB_PORT="${AUTHELIA_STORAGE_POSTGRES_PORT:-5432}"

echo "Waiting for database at $DB_HOST:$DB_PORT..."

while ! nc -w 1 "$DB_HOST" "$DB_PORT" < /dev/null > /dev/null 2>&1; do
    echo "Database not ready. Retrying in 2s..."
    sleep 2
done

# Check if Authelia has been configured before
#  Verify presence of marker file to support replicated deployments
if [ ! -f "$MARKER_FILE" ]; then
    echo "First run detected. Configuring Authelia..."

    # Inject jwks key from secrets
    if [ -f "$SECRET_FILE" ]; then
        echo "Injecting jwks key from secrets"
        # keep space indentation for yaml (ugh!)
        JWKS_KEY=$(sed 's/^/          /' "$SECRET_FILE")
        
        # Replace the placeholder in configuration.yml with the actual key content
        sed -i '/JWKS_PRIVATE_KEY_CONTENT/{
            r /dev/stdin
            d
        }' "$CONFIG" <<EOF
$JWKS_KEY
EOF
    else
        echo "WARNING: Secret file $SECRET_FILE not found!"
    fi

    # [cite: 76] Initialize the database (migrate up)
    echo "Initialize Authelia database schema..."
    authelia storage migrate up -c "$CONFIG" || echo "Migration skipped (schema may already be up to date)"

    # Mark Authelia as configured
    #  Create marker file to prevent re-configuration in replicas/restarts
    touch "$MARKER_FILE"
    echo "Authelia configuration completed."
else
    echo "Authelia already configured (marker found). Skipping setup."
fi

# Execute the original entrypoint
# [cite: 77] Start the application normally
echo "Starting Authelia..."
exec "$@"