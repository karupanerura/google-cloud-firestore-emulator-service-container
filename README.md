# Firestore Emulator Service Container

A multi-platform Firestore emulator image optimized for GitHub Actions service
containers. It is based on the versioned Debian `stable` Google Cloud CLI image
and is published for `linux/amd64` and `linux/arm64`.

Published tags include `latest`, semantic release tags such as `0.1.0`, and a
Cloud SDK compatibility tag such as `gcloud-572.0.0`. The `gcloud-*` tag makes
the bundled Google Cloud CLI and Firestore emulator release explicit.

## GitHub Actions

Jobs running directly on an Ubuntu runner must publish the emulator port:

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    services:
      firestore:
        image: ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
        ports:
          - 8080:8080
    env:
      FIRESTORE_EMULATOR_HOST: 127.0.0.1:8080
    steps:
      - uses: actions/checkout@v4
      - run: your-test-command
```

When the job itself runs in a container, service containers share a Docker
network and are addressed by the service name. Port publishing is unnecessary:

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    container: node:24-bookworm
    services:
      firestore:
        image: ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
    env:
      FIRESTORE_EMULATOR_HOST: firestore:8080
    steps:
      - uses: actions/checkout@v4
      - run: npm test
```

### Datastore Mode

```yaml
services:
  firestore:
    image: ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
    env:
      FIRESTORE_EMULATOR_DATABASE_MODE: datastore-mode
      FIRESTORE_EMULATOR_PROJECT_ID: test-project
    ports:
      - 8080:8080
```

### Inline Security Rules

Service containers start before workflow steps, including checkout. Pass rules
inline when they must come from the workflow configuration:

```yaml
services:
  firestore:
    image: ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
    env:
      FIRESTORE_EMULATOR_RULES_CONTENT: |-
        rules_version = '2';
        service cloud.firestore {
          match /databases/{database}/documents {
            match /{document=**} {
              allow read, write: if false;
            }
          }
        }
    ports:
      - 8080:8080
```

Additional `gcloud emulators firestore start` flags can be supplied using the
service `command` field:

```yaml
services:
  firestore:
    image: ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
    command: --verbosity=debug
```

## Compatibility

GitHub Actions creates service containers before all steps and removes them
after all steps have completed. This lifecycle determines which emulator
features can be used reliably.

| Feature | Service container | Managed `docker run` | Notes |
| --- | --- | --- | --- |
| Firestore Native / Datastore mode | Supported | Supported | Set `FIRESTORE_EMULATOR_DATABASE_MODE`. |
| Standard / Enterprise edition | Supported | Supported | Set `FIRESTORE_EMULATOR_EDITION`. |
| Project ID | Supported | Supported | Set `FIRESTORE_EMULATOR_PROJECT_ID`. |
| Host and port | Supported | Supported | Internal port 8080 is recommended for services. |
| Inline security rules | Supported | Supported | Use `FIRESTORE_EMULATOR_RULES_CONTENT`. |
| Rules file path | Conditional | Supported | The file must already exist in the image or a mount available at service creation. Checkout is too late. |
| Data import | Conditional | Supported | Import data must already exist in the image or an available mount. Checkout is too late. |
| Export on exit | Not supported | Not guaranteed | A service exits after artifact steps, and emulator 572 did not reliably export when stopped by container signals. |
| Immediate-exit flags such as `--licenses` | Not supported | Supported | GitHub requires a service to remain running and healthy. |
| Other non-file flags | Supported | Supported | Supply them through the service `command`. |

Named volumes and host bind mounts are accepted by GitHub Actions, but files
created by checkout cannot be used to start a service because checkout happens
after service creation. A derived image containing rules or fixtures can use
`FIRESTORE_EMULATOR_RULES` and `FIRESTORE_EMULATOR_IMPORT_DATA`.

## Configuration

| Environment variable | Default | Purpose |
| --- | --- | --- |
| `FIRESTORE_EMULATOR_HOST_PORT` | `0.0.0.0:8080` | Emulator bind address and port. |
| `FIRESTORE_EMULATOR_DATABASE_MODE` | `firestore-native` | `firestore-native` or `datastore-mode`. |
| `FIRESTORE_EMULATOR_EDITION` | gcloud default | `standard` or `enterprise`. |
| `FIRESTORE_EMULATOR_PROJECT_ID` | gcloud default | Emulator project ID. |
| `FIRESTORE_EMULATOR_RULES_CONTENT` | unset | Complete security rules text, written to a temporary file. |
| `FIRESTORE_EMULATOR_RULES` | unset | Security rules file path. Cannot be combined with rules content. |
| `FIRESTORE_EMULATOR_IMPORT_DATA` | unset | Import metadata file path. |
| `FIRESTORE_EMULATOR_EXPORT_ON_EXIT` | unset | Export directory written during graceful shutdown. |

Arguments beginning with `--` are appended to the emulator command. Any other
first argument is executed directly, for example:

```console
docker run --rm ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest gcloud version
```

The image runs as the `cloudsdk` user (UID and GID 1000) by default. Commands
that require administrative access must opt in explicitly with `--user root`.

## Local Usage

```console
docker run --rm -p 8080:8080 \
  -e FIRESTORE_EMULATOR_PROJECT_ID=test-project \
  ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
```

### Import

Import requires data produced by a compatible Firestore emulator export. The
value points to an `*.overall_export_metadata` file that is available when the
container starts:

```console
docker run --rm -p 8080:8080 \
  -v "$PWD/firestore-data:/data" \
  -e FIRESTORE_EMULATOR_IMPORT_DATA=/data/input/input.overall_export_metadata \
  ghcr.io/karupanerura/google-cloud-firestore-emulator-service-container:latest
```

`FIRESTORE_EMULATOR_EXPORT_ON_EXIT` is passed through to the upstream emulator,
but it is not a supported persistence mechanism for this image. During testing,
Firestore emulator 572 did not reliably write an export when Docker stopped the
container with SIGINT or SIGTERM. Use application-level fixture setup in tests,
or run an export tool whose completion can be awaited before artifact upload.

## Development

```console
mise install
tests/entrypoint_test.sh
tests/healthcheck_test.sh
shellcheck docker-entrypoint.sh healthcheck.sh tests/*.sh
hadolint --ignore DL3008 Dockerfile
actionlint
docker build -t firestore-emulator:test .
IMAGE_NAME=firestore-emulator:test tests/integration_test.sh
```

## License

[MIT](LICENSE)
