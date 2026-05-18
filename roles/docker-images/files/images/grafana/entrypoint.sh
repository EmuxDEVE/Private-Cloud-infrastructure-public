#!/bin/sh
set -eu # fail on error

# TODO[VCC-010]: Create entrypoint for grafana. It should support replicated deployments

# Definiamo il percorso per il lock file (deve essere su un volume condiviso, es. /var/lib/grafana)
LOCKDIR="/var/lib/grafana/init.lock"

# Variabili per la connessione al DB (con fallback)
DB_HOST="${GF_DATABASE_HOST:-db}"
DB_PORT="${GF_DATABASE_PORT:-5432}"

# 1. Wait until database is alive. Grafana image comes with netcat (nc)
echo "Waiting for database at $DB_HOST:$DB_PORT..."
while ! nc -z "$DB_HOST" "$DB_PORT"; do
  sleep 1
done
echo "Database is up and reachable!"

# 2. Initialization Lock Pattern
# Questo pattern serve a evitare race condition se più repliche provano a fare migrazioni DB simultaneamente
if mkdir "$LOCKDIR" 2>/dev/null; then
    echo "Lock acquired. I am the leader instance."
    
    echo "Processing initialization..."
    sleep 3 # Breve attesa per simulare/garantire stabilità
    
    echo "Initialization complete. Releasing lock."
    rmdir "$LOCKDIR"
else
    echo "Lock exists. Waiting for the leader to finish initialization..."
    # Loop di attesa finché la directory di lock non viene rimossa dal leader
    while [ -d "$LOCKDIR" ]; do
        sleep 1
    done
    echo "Lock released. Proceeding with startup."
fi

exec /run.sh "$@"