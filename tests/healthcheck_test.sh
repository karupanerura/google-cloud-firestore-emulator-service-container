#!/usr/bin/env bash

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

cat >"$tmpdir/nc" <<'EOF'
#!/bin/sh
printf '%s\n' "$@"
EOF
chmod +x "$tmpdir/nc"

assert_target() {
  local host_port=$1
  local expected_host=$2
  local expected_port=$3
  local output

  output=$(PATH="$tmpdir:$PATH" FIRESTORE_EMULATOR_HOST_PORT="$host_port" "$repo_root/healthcheck.sh")
  mapfile -t args <<<"$output"
  test "${args[0]}" = -z
  test "${args[1]}" = "$expected_host"
  test "${args[2]}" = "$expected_port"
}

assert_invalid() {
  local host_port=$1

  if PATH="$tmpdir:$PATH" FIRESTORE_EMULATOR_HOST_PORT="$host_port" "$repo_root/healthcheck.sh" 2>/dev/null; then
    echo "expected invalid host-port to fail: $host_port" >&2
    exit 1
  fi
}

assert_target 0.0.0.0:8080 127.0.0.1 8080
assert_target 127.0.0.2:9090 127.0.0.2 9090
assert_target localhost:8080 localhost 8080
assert_target '[::]:8080' ::1 8080
assert_target '[::1]:9090' ::1 9090

assert_invalid localhost
assert_invalid :8080
assert_invalid localhost:not-a-port
assert_invalid '[::1]'

echo 'healthcheck tests passed'
