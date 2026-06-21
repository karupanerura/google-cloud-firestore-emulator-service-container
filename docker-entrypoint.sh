#!/usr/bin/env bash

set -euo pipefail

die() {
  printf 'firestore-emulator: %s\n' "$*" >&2
  exit 2
}

if (($# > 0)) && [[ $1 != --* ]]; then
  exec "$@"
fi

host_port=${FIRESTORE_EMULATOR_HOST_PORT:-0.0.0.0:8080}
database_mode=${FIRESTORE_EMULATOR_DATABASE_MODE:-firestore-native}

case "$database_mode" in
  firestore-native|datastore-mode) ;;
  *) die "FIRESTORE_EMULATOR_DATABASE_MODE must be firestore-native or datastore-mode" ;;
esac

args=(
  emulators firestore start
  "--host-port=${host_port}"
  "--database-mode=${database_mode}"
)

if [[ -n ${FIRESTORE_EMULATOR_EDITION:-} ]]; then
  case "$FIRESTORE_EMULATOR_EDITION" in
    standard|enterprise) ;;
    *) die "FIRESTORE_EMULATOR_EDITION must be standard or enterprise" ;;
  esac
  args+=("--edition=${FIRESTORE_EMULATOR_EDITION}")
fi

if [[ -n ${FIRESTORE_EMULATOR_PROJECT_ID:-} ]]; then
  args+=("--project=${FIRESTORE_EMULATOR_PROJECT_ID}")
fi

if [[ -n ${FIRESTORE_EMULATOR_RULES_CONTENT:-} && -n ${FIRESTORE_EMULATOR_RULES:-} ]]; then
  die "FIRESTORE_EMULATOR_RULES_CONTENT and FIRESTORE_EMULATOR_RULES cannot be used together"
fi

if [[ -n ${FIRESTORE_EMULATOR_RULES_CONTENT:-} ]]; then
  rules_file=$(mktemp /tmp/firestore-rules.XXXXXX)
  printf '%s\n' "$FIRESTORE_EMULATOR_RULES_CONTENT" >"$rules_file"
  args+=("--rules=${rules_file}")
elif [[ -n ${FIRESTORE_EMULATOR_RULES:-} ]]; then
  args+=("--rules=${FIRESTORE_EMULATOR_RULES}")
fi

if [[ -n ${FIRESTORE_EMULATOR_IMPORT_DATA:-} ]]; then
  args+=("--import-data=${FIRESTORE_EMULATOR_IMPORT_DATA}")
fi

if [[ -n ${FIRESTORE_EMULATOR_EXPORT_ON_EXIT:-} ]]; then
  args+=("--export-on-exit=${FIRESTORE_EMULATOR_EXPORT_ON_EXIT}")
fi

args+=("$@")
exec gcloud "${args[@]}"
