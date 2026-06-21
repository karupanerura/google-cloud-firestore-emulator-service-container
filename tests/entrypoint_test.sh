#!/usr/bin/env bash

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

cat >"$tmpdir/gcloud" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@"
EOF
chmod +x "$tmpdir/gcloud"

run_entrypoint() {
  PATH="$tmpdir:$PATH" "$repo_root/docker-entrypoint.sh" "$@"
}

output=$(run_entrypoint --verbosity=debug)
grep -Fx -- 'emulators' <<<"$output"
grep -Fx -- 'firestore' <<<"$output"
grep -Fx -- 'start' <<<"$output"
grep -Fx -- '--host-port=0.0.0.0:8080' <<<"$output"
grep -Fx -- '--database-mode=firestore-native' <<<"$output"
grep -Fx -- '--verbosity=debug' <<<"$output"

output=$(
  FIRESTORE_EMULATOR_DATABASE_MODE=datastore-mode \
  FIRESTORE_EMULATOR_EDITION=enterprise \
  FIRESTORE_EMULATOR_PROJECT_ID=test-project \
  FIRESTORE_EMULATOR_IMPORT_DATA=/data/input.overall_export_metadata \
  FIRESTORE_EMULATOR_EXPORT_ON_EXIT=/data/export \
  run_entrypoint
)
grep -Fx -- '--database-mode=datastore-mode' <<<"$output"
grep -Fx -- '--edition=enterprise' <<<"$output"
grep -Fx -- '--project=test-project' <<<"$output"
grep -Fx -- '--import-data=/data/input.overall_export_metadata' <<<"$output"
grep -Fx -- '--export-on-exit=/data/export' <<<"$output"

rules=$'rules_version = "2";\nservice cloud.firestore { match /databases/{database}/documents { match /{document=**} { allow read: if true; } } }'
output=$(FIRESTORE_EMULATOR_RULES_CONTENT="$rules" run_entrypoint)
rules_path=$(sed -n 's/^--rules=//p' <<<"$output")
test -n "$rules_path"
cmp -s <(printf '%s\n' "$rules") "$rules_path"
rm -f "$rules_path"

if FIRESTORE_EMULATOR_RULES_CONTENT=x FIRESTORE_EMULATOR_RULES=/rules run_entrypoint 2>/dev/null; then
  echo 'expected conflicting rules settings to fail' >&2
  exit 1
fi

output=$(run_entrypoint printf '%s' direct-command)
test "$output" = direct-command

echo 'entrypoint tests passed'
