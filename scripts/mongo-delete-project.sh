#!/bin/bash
cd "$(dirname "$0")/.."
# Delete a Boozang project and every document referencing it, via mongosh.
#
# Dry run by default - prints per-collection counts and deletes nothing.
# Pass --apply to execute. The delete is IRREVERSIBLE and the target mongod is
# standalone (no transactions, no oplog): take a backup first and verify it.
#
# Usage:
#   # 1. open the tunnel (separate shell, stays open)
#   bash scripts/tunnel_database.sh              # AI  -> localhost:9999
#   bash scripts/tunnel_database-eu.sh           # EU  -> localhost:10999
#
#   # 2. back up, and pull the archive down (no off-site copy exists)
#   ssh ubuntu@db1bh.boozang.com "sudo /usr/local/bin/mongodb-backup.sh hourly"
#   bash scripts/backup-fetch-bh.sh
#
#   # 3. dry run, then apply
#   MONGO_URI='mongodb://...@localhost:9999/?authSource=admin' \
#     bash scripts/mongo-delete-project.sh 67a3cc130f3253380b50e3a9 AuditDashboard
#   MONGO_URI='...' bash scripts/mongo-delete-project.sh <id> <name> --apply
#
# MONGO_URI is required and deliberately not defaulted here - the credential
# should come from your shell, not from a file in this repo.
set -e

PROJECT_ID="$1"
PROJECT_NAME="$2"
APPLY_FLAG="$3"
DBNAME="${DBNAME:-boozang-production}"
IMAGE="mongodb/mongodb-community-server:latest"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ -z "$PROJECT_ID" ] || [ -z "$PROJECT_NAME" ]; then
  echo "Usage: MONGO_URI='mongodb://...' $0 <project_id> <project_name> [--apply]"
  echo "  project_name must match the stored name exactly - it is the guard"
  echo "  against deleting a similarly named project by mistaken id."
  exit 1
fi

if [ -z "$MONGO_URI" ]; then
  echo "ERROR: MONGO_URI is not set. See the usage comment at the top of this script."
  exit 1
fi

APPLY=false
if [ "$APPLY_FLAG" = "--apply" ]; then
  APPLY=true
elif [ -n "$APPLY_FLAG" ]; then
  echo "Unknown option: $APPLY_FLAG (expected --apply)"
  exit 1
fi

# mongosh runs in docker: the macOS homebrew mongosh is an Intel build and dies
# with "Bad CPU type" on Apple silicon. host.docker.internal reaches the tunnel
# listening on the host's loopback.
URI="${MONGO_URI//localhost/host.docker.internal}"

if [ "$APPLY" = "true" ]; then
  echo "About to PERMANENTLY DELETE project \"$PROJECT_NAME\" ($PROJECT_ID) from $DBNAME."
  echo "This cannot be undone. Confirm you have a verified backup."
  read -r -p "Type the project name to proceed: " CONFIRM
  if [ "$CONFIRM" != "$PROJECT_NAME" ]; then
    echo "Aborted - input did not match."
    exit 1
  fi
fi

docker run --rm --add-host=host.docker.internal:host-gateway \
  -v "$SCRIPT_DIR:/scripts:ro" \
  "$IMAGE" mongosh "$URI" --quiet \
  --eval "var PROJECT_ID='$PROJECT_ID', PROJECT_NAME='$PROJECT_NAME', DBNAME='$DBNAME', APPLY=$APPLY;" \
  /scripts/mongo-delete-project.js
