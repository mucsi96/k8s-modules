#!/bin/bash
set -euo pipefail

# Runs the apply-time firewall step against a fake SCP API that, like Netcup,
# rejects firewall policy listings with a limit above 200.

script_directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
temporary_directory=$(mktemp -d)
trap 'rm -rf -- "$temporary_directory"' EXIT
mkdir "$temporary_directory/bin"

cat >"$temporary_directory/bin/curl" <<'EOF'
#!/bin/bash
set -euo pipefail

method=GET
url=
while (($#)); do
  case $1 in
    --request) shift; method=$1 ;;
    --header|--data-binary|--connect-timeout|--max-time) shift ;;
    -*) ;;
    *) url=$1 ;;
  esac
  shift
done
path=${url#https://scp.test}
printf '%s %s\n' "$method" "$path" >>"$REQUEST_LOG"

case "$method $path" in
  "GET /api/v1/users/42/firewall-policies?limit="*)
    if ((${path##*limit=} > 200)); then
      printf '%s\n' '{"code":null,"message":"Validation failed","errors":[{"field":"limit","message":"must be less than or equal to 200"}]}'
      exit 22
    fi
    printf '%s\n' '[]'
    ;;
  "POST /api/v1/users/42/firewall-policies") printf '%s\n' '{"id":7}' ;;
  "GET /api/v1/servers/9/interfaces/aa:bb/firewall") printf '%s\n' '{"copiedPolicies":[{"id":1}]}' ;;
  "PUT /api/v1/servers/9/interfaces/aa:bb/firewall") printf '%s\n' '{"uuid":"task-1"}' ;;
  "GET /api/v1/tasks/task-1") printf '%s\n' '{"state":"FINISHED"}' ;;
  *)
    echo "unexpected request: $method $path" >&2
    exit 22
    ;;
esac
EOF
chmod +x "$temporary_directory/bin/curl"

export REQUEST_LOG="$temporary_directory/requests"
PATH="$temporary_directory/bin:$PATH" \
  NETCUP_API_URL=https://scp.test \
  NETCUP_TOKEN=access-token \
  NETCUP_TOKEN_REFRESH_AT=$(($(date +%s) + 3600)) \
  NETCUP_USER_ID=42 \
  SERVER_ID=9 \
  INTERFACE_MAC=aa:bb \
  FIREWALL_POLICY_NAME=test-cloudflare-https \
  FIREWALL_POLICY_BODY='{"name":"test-cloudflare-https"}' \
  bash "$script_directory/netcup_api.sh" firewall

grep -q '^GET /api/v1/users/42/firewall-policies?limit=' "$REQUEST_LOG"
grep -q '^PUT /api/v1/servers/9/interfaces/aa:bb/firewall$' "$REQUEST_LOG"
