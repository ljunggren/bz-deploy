#!/bin/bash
#
# Cloudflare DNS management for boozang.com
# Usage:
#   dns-manage.sh list                        List all records
#   dns-manage.sh get <name>                  Show record details
#   dns-manage.sh add <name> <ip>             Add A record (dns-only)
#   dns-manage.sh update <name> <ip>          Update A record
#   dns-manage.sh delete <name>               Delete record (with confirmation)
#   dns-manage.sh export                      Export all records as CSV
#
# Requires: CLOUDFLARE_API_TOKEN env var.
#           The token lives in Keychain, not in a shell profile. Run this
#           script through the `cf` helper defined in ~/.bash_profile, which
#           loads it for the duration of the command:
#
#             cf boozang ./scripts/dns-manage.sh list
#
#           Use the `boozang` profile from this repo. Never `cf codeandmotion`.

set -euo pipefail

ZONE_ID="0a114753d8c7f0db0979272e0e8a2e41"
API_BASE="https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records"
DOMAIN="boozang.com"

if [ -z "${CLOUDFLARE_API_TOKEN:-}" ]; then
  echo "Error: CLOUDFLARE_API_TOKEN not set"
  echo "Run this script through the cf helper so the token stays in Keychain:"
  echo "  cf boozang $0 ${*:-list}"
  exit 1
fi

cf_api() {
  local method=$1 endpoint=$2
  shift 2
  curl -s -X "$method" "$endpoint" \
    -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
    -H "Content-Type: application/json" \
    "$@"
}

get_record_id() {
  local name=$1
  # Append domain if not already fully qualified
  if [[ "$name" != *"$DOMAIN"* ]]; then
    if [ "$name" = "@" ]; then
      name="$DOMAIN"
    else
      name="$name.$DOMAIN"
    fi
  fi
  cf_api GET "$API_BASE?name=$name&type=A" | python3 -c "
import json, sys
data = json.load(sys.stdin)
results = data['result']
if not results:
    print('')
else:
    print(results[0]['id'])
" 2>/dev/null
}

cmd_list() {
  cf_api GET "$API_BASE?per_page=100" | python3 -c "
import json, sys
data = json.load(sys.stdin)
records = data['result']
print(f'boozang.com DNS records ({len(records)} total)\n')
print(f'{\"TYPE\":<6} {\"NAME\":<40} {\"VALUE\":<50} {\"PROXY\":<8} {\"TTL\"}')
print('-' * 115)
for r in sorted(records, key=lambda x: (x['type'], x['name'])):
    proxy = 'proxied' if r.get('proxied') else 'dns-only'
    ttl = 'auto' if r['ttl'] == 1 else str(r['ttl'])
    print(f\"{r['type']:<6} {r['name']:<40} {str(r['content'])[:50]:<50} {proxy:<8} {ttl}\")
"
}

cmd_get() {
  local name=$1
  if [[ "$name" != *"$DOMAIN"* ]]; then
    if [ "$name" = "@" ]; then name="$DOMAIN"; else name="$name.$DOMAIN"; fi
  fi
  cf_api GET "$API_BASE?name=$name" | python3 -c "
import json, sys
data = json.load(sys.stdin)
for r in data['result']:
    print(f\"Type:    {r['type']}\")
    print(f\"Name:    {r['name']}\")
    print(f\"Content: {r['content']}\")
    print(f\"TTL:     {'auto' if r['ttl'] == 1 else r['ttl']}\")
    print(f\"Proxied: {r.get('proxied', False)}\")
    print(f\"ID:      {r['id']}\")
    print()
"
}

cmd_add() {
  local name=$1 ip=$2
  echo "Adding A record: $name.$DOMAIN -> $ip (dns-only)"
  result=$(cf_api POST "$API_BASE" \
    --data "{\"type\":\"A\",\"name\":\"$name\",\"content\":\"$ip\",\"ttl\":3600,\"proxied\":false}")
  success=$(echo "$result" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['success'])")
  if [ "$success" = "True" ]; then
    echo "OK"
  else
    echo "FAILED:"
    echo "$result" | python3 -c "import json,sys; d=json.load(sys.stdin); [print(e['message']) for e in d.get('errors',[])]"
    exit 1
  fi
}

cmd_update() {
  local name=$1 ip=$2
  record_id=$(get_record_id "$name")
  if [ -z "$record_id" ]; then
    echo "Error: No A record found for $name.$DOMAIN"
    exit 1
  fi
  echo "Updating A record: $name.$DOMAIN -> $ip"
  result=$(cf_api PATCH "$API_BASE/$record_id" \
    --data "{\"content\":\"$ip\"}")
  success=$(echo "$result" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['success'])")
  if [ "$success" = "True" ]; then
    echo "OK"
  else
    echo "FAILED:"
    echo "$result" | python3 -c "import json,sys; d=json.load(sys.stdin); [print(e['message']) for e in d.get('errors',[])]"
    exit 1
  fi
}

cmd_delete() {
  local name=$1
  record_id=$(get_record_id "$name")
  if [ -z "$record_id" ]; then
    echo "Error: No A record found for $name.$DOMAIN"
    exit 1
  fi
  echo "About to delete A record: $name.$DOMAIN (id: $record_id)"
  read -p "Are you sure? [y/N] " confirm
  if [[ "$confirm" != [yY] ]]; then
    echo "Cancelled"
    exit 0
  fi
  result=$(cf_api DELETE "$API_BASE/$record_id")
  success=$(echo "$result" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['success'])")
  if [ "$success" = "True" ]; then
    echo "Deleted"
  else
    echo "FAILED"
    exit 1
  fi
}

cmd_export() {
  cf_api GET "$API_BASE?per_page=100" | python3 -c "
import json, sys
data = json.load(sys.stdin)
records = data['result']
print('Type, Name, TTL, Value')
for r in sorted(records, key=lambda x: (x['type'], x['name'])):
    name = r['name'].replace('.$DOMAIN', '').replace('$DOMAIN', '@')
    print(f\"{r['type']},{name},{r['ttl']},{r['content']}\")
"
}

case "${1:-}" in
  list)    cmd_list ;;
  get)     cmd_get "${2:?Usage: dns-manage.sh get <name>}" ;;
  add)     cmd_add "${2:?Usage: dns-manage.sh add <name> <ip>}" "${3:?Missing IP}" ;;
  update)  cmd_update "${2:?Usage: dns-manage.sh update <name> <ip>}" "${3:?Missing IP}" ;;
  delete)  cmd_delete "${2:?Usage: dns-manage.sh delete <name>}" ;;
  export)  cmd_export ;;
  *)
    echo "Cloudflare DNS management for boozang.com"
    echo ""
    echo "Usage: $0 <command> [args]"
    echo ""
    echo "Commands:"
    echo "  list                 List all DNS records"
    echo "  get <name>           Show record details"
    echo "  add <name> <ip>      Add A record (dns-only)"
    echo "  update <name> <ip>   Update A record IP"
    echo "  delete <name>        Delete A record (with confirmation)"
    echo "  export               Export all records as CSV"
    echo ""
    echo "Examples:"
    echo "  $0 list"
    echo "  $0 add newserver 1.2.3.4"
    echo "  $0 update staging-bh 5.6.7.8"
    echo "  $0 delete oldserver"
    echo ""
    echo "Requires: CLOUDFLARE_API_TOKEN - supplied by the cf helper:"
    echo "  cf boozang $0 list"
    ;;
esac
