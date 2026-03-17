#!/bin/bash
set -e

echo "Waiting for primary PostgreSQL to be ready..."
until pg_isready -h postgres-primary -p 5432 -U postgres -d appdb; do
  sleep 2
done

echo "Primary is accepting connections."

echo "Waiting until replication user exists..."
until PGPASSWORD=postgres psql -h postgres-primary -U postgres -d appdb -tAc "SELECT 1 FROM pg_roles WHERE rolname='replicator'" | grep -q 1; do
  sleep 2
done

echo "Replication user exists. Proceeding..."

if [ ! -s "/var/lib/postgresql/data/PG_VERSION" ]; then
  echo "Replica data directory is empty. Cloning from primary..."

  rm -rf /var/lib/postgresql/data/*

  PGPASSWORD=replicator_password pg_basebackup \
    -h postgres-primary \
    -D /var/lib/postgresql/data \
    -U replicator \
    -Fp \
    -Xs \
    -P \
    -R

  chown -R postgres:postgres /var/lib/postgresql/data
  chmod 700 /var/lib/postgresql/data
fi

echo "Starting replica..."
exec docker-entrypoint.sh postgres