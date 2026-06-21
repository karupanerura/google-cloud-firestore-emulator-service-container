#!/bin/sh

set -eu

host_port=${FIRESTORE_EMULATOR_HOST_PORT:-0.0.0.0:8080}
bracketed=0

case "$host_port" in
  \[*\]:*)
    bracketed=1
    host=${host_port#\[}
    host=${host%%\]*}
    port=${host_port##*:}
    ;;
  \[*|*\]*)
    echo "invalid FIRESTORE_EMULATOR_HOST_PORT: $host_port" >&2
    exit 1
    ;;
  *:*)
    host=${host_port%:*}
    port=${host_port##*:}
    ;;
  *)
    echo "invalid FIRESTORE_EMULATOR_HOST_PORT: $host_port" >&2
    exit 1
    ;;
esac

case "$host" in
  '')
    echo "invalid FIRESTORE_EMULATOR_HOST_PORT: $host_port" >&2
    exit 1
    ;;
esac

if [ "$bracketed" -eq 0 ]; then
  case "$host" in
    *:*)
      echo "invalid FIRESTORE_EMULATOR_HOST_PORT: $host_port" >&2
      exit 1
      ;;
  esac
fi

case "$port" in
  ''|*[!0-9]*)
    echo "invalid FIRESTORE_EMULATOR_HOST_PORT: $host_port" >&2
    exit 1
    ;;
esac

case "$host" in
  0.0.0.0) host=127.0.0.1 ;;
  ::) host=::1 ;;
esac

nc -z "$host" "$port"
