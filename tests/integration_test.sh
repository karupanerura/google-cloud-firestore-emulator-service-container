#!/usr/bin/env bash

set -euo pipefail

image=${IMAGE_NAME:-firestore-emulator:test}
containers=()
tmpdir=$(mktemp -d)
chmod 0755 "$tmpdir"

cleanup() {
  if ((${#containers[@]})); then
    docker rm -f "${containers[@]}" >/dev/null 2>&1 || true
  fi
  rm -rf "$tmpdir"
}
trap cleanup EXIT

wait_healthy() {
  local container=$1
  local status
  for _ in {1..60}; do
    status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$container")
    case "$status" in
      healthy) return 0 ;;
      unhealthy|exited|dead)
        docker logs "$container" >&2
        return 1
        ;;
    esac
    sleep 1
  done
  docker logs "$container" >&2
  return 1
}

start_container() {
  local name=$1
  shift
  docker run -d --name "$name" "$@" "$image"
  containers+=("$name")
  wait_healthy "$name"
}

suffix="${RANDOM}-$$"

native="firestore-native-$suffix"
start_container "$native" -e FIRESTORE_EMULATOR_PROJECT_ID=test-project
docker logs "$native" 2>&1 | grep -F 'Dev App Server is now running'

custom_host="firestore-custom-host-$suffix"
start_container "$custom_host" -e FIRESTORE_EMULATOR_HOST_PORT=127.0.0.2:8080

datastore="firestore-datastore-$suffix"
start_container "$datastore" -e FIRESTORE_EMULATOR_DATABASE_MODE=datastore-mode
docker logs "$datastore" 2>&1 | grep -F 'Dev App Server is now running'

rules="firestore-rules-$suffix"
rules_content='rules_version = "2"; service cloud.firestore { match /databases/{database}/documents { match /{document=**} { allow read: if false; } } }'
start_container "$rules" -e FIRESTORE_EMULATOR_RULES_CONTENT="$rules_content"

mkdir -p "$tmpdir/rules"
printf '%s\n' "$rules_content" >"$tmpdir/rules/firestore.rules"
rules_file="firestore-rules-file-$suffix"
start_container "$rules_file" \
  -v "$tmpdir/rules:/fixtures:ro" \
  -e FIRESTORE_EMULATOR_RULES=/fixtures/firestore.rules

docker run --rm "$image" gcloud version | grep -F 'Google Cloud SDK'
docker run --rm "$image" --help | grep -F 'gcloud emulators firestore start'

mkdir -p "$tmpdir/export"
chmod 0777 "$tmpdir/export"
exporter="firestore-export-$suffix"
start_container "$exporter" \
  -v "$tmpdir/export:/data" \
  -e FIRESTORE_EMULATOR_EXPORT_ON_EXIT=/data/export
docker logs "$exporter" 2>&1 | grep -F -- '--export-on-exit=/data/export'
docker stop --timeout 30 "$exporter" >/dev/null

test "$(docker run --rm "$image" id -u)" = 1000

echo 'integration tests passed'
