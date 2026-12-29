#!/bin/bash
# Deploy doer.boozang.com from a doer checkout (default ../doer): builds the
# extension's zips, then copies the site and the full zip to mgmt1bh.
#   scripts/doer-site-deploy.sh [path/to/doer] [extra ansible-playbook args, e.g. --check]
set -euo pipefail
cd "$(dirname "$0")/.."

DOER="${1:-../doer}"
shift || true
DOER="$(cd "$DOER" && pwd)"

VERSION="$(node -p "require('$DOER/extension/manifest.json').version")"
if ! grep -q "downloads/doer-full-$VERSION.zip" "$DOER/site/index.html"; then
  echo "site/index.html doesn't link downloads/doer-full-$VERSION.zip: update its download link first" >&2
  exit 1
fi

echo "Doer $VERSION from $DOER ($(git -C "$DOER" rev-parse --abbrev-ref HEAD) @ $(git -C "$DOER" rev-parse --short HEAD))"
(cd "$DOER" && npm run --silent build)

ansible-playbook -i inventories/management-bh doer-site.yml -e "doer_repo=$DOER" "$@"
