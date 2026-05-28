---
name: druid-local-setup
description: Builds Apache Druid from source and starts a single-node local cluster with optional web console dev server. Use when the user asks to run Druid locally, set up local dev, start the cluster, or get Option A working from this repository.
---

# Druid local setup (Option A)

Build the distribution tarball, extract it, start `./bin/start-druid`, and optionally run the web console dev server.

## Prerequisites

Verify or install before building:

| Tool | Requirement |
|------|-------------|
| JDK | 21 or 25 officially supported; set `JAVA_HOME` |
| Maven | 3.x (`brew install maven`) |
| Python 3 | `pip3 install pyyaml` (required for `-Pdist`) |
| Node.js | Only for web console UI (`web-console/`) |

On macOS, if Maven fails on `generate-binary-license.py` with `ModuleNotFoundError: yaml`, export:

```bash
export PYTHONPATH="$HOME/Library/Python/3.9/lib/python/site-packages"
```

Adjust the Python version in the path if needed (`python3 -c "import yaml; print(yaml.__file__)"`).

If the installed JDK is not 21 or 25 (e.g. JDK 26), set before starting Druid:

```bash
export DRUID_SKIP_JAVA_CHECK=1
```

## Quick start

From the repository root, run the helper script:

```bash
./.cursor/skills/druid-local-setup/scripts/setup-druid-local.sh
```

Options:

- `--skip-build` — use an existing tarball in `distribution/target/`
- `--no-console` — skip web console dev server
- `--memory 8g` — memory passed to `./bin/start-druid` (default `8g`)

## Manual workflow

### 1. Build distribution

```bash
export PATH="/opt/homebrew/bin:$PATH"
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home 2>/dev/null)}"
export PYTHONPATH="${PYTHONPATH:-$HOME/Library/Python/3.9/lib/python/site-packages}"

mvn clean install -Pdist -T1C -DskipTests -Dweb.console.skip=true \
  -Dforbiddenapis.skip=true -Dcheckstyle.skip=true -Dpmd.skip=true \
  -Dmaven.javadoc.skip=true -Denforcer.skip=true
```

If the build fails only on `:distribution`, resume with:

```bash
mvn install -rf :distribution -Pdist -T1C -DskipTests -Dweb.console.skip=true \
  -Dforbiddenapis.skip=true -Dcheckstyle.skip=true -Dpmd.skip=true \
  -Dmaven.javadoc.skip=true -Denforcer.skip=true
```

Alternative (web-console team's script, adds test extensions):

```bash
cd web-console && ./script/druid build
```

### 2. Extract and start cluster

```bash
VERSION=$(mvn -q -DforceStdout help:evaluate -Dexpression=project.version)
DIST="distribution/target/apache-druid-${VERSION}-bin.tar.gz"

cd distribution/target
tar xzf "apache-druid-${VERSION}-bin.tar.gz"
cd "apache-druid-${VERSION}"
mkdir -p log

export DRUID_SKIP_JAVA_CHECK="${DRUID_SKIP_JAVA_CHECK:-1}"
./bin/start-druid -m 8g
```

Run in the background for a non-blocking terminal:

```bash
./bin/start-druid -m 8g 2>&1 | tee log/start-druid.log &
```

### 3. Web console (when build used `-Dweb.console.skip=true`)

The tarball will not include the bundled UI. Start the dev server:

```bash
cd web-console
npm install          # first time only
npm run compile      # first time or after SCSS changes
npm start            # http://localhost:18081/unified-console.html
```

## Verify

Wait until services respond (may take 30–60s):

```bash
curl -sf http://localhost:8888/status
curl -sf http://localhost:8888/proxy/coordinator/status
curl -sf -X POST http://localhost:8888/druid/v2/sql \
  -H 'Content-Type: application/json' \
  -d '{"query":"SELECT 1 AS ok"}'
```

| Service | URL |
|---------|-----|
| Router / SQL API | http://localhost:8888 |
| Web console (dev) | http://localhost:18081/unified-console.html |
| Coordinator | http://localhost:8081 |

Sample ingestion data: `examples/quickstart/tutorial/wikiticker-2015-09-12-sampled.json.gz`

Logs: `distribution/target/apache-druid-<version>/log/`

## Troubleshooting

- **`pyyaml` during build** — install with `pip3 install pyyaml` and set `PYTHONPATH` (see above).
- **Java version rejected** — `export DRUID_SKIP_JAVA_CHECK=1` or install JDK 21.
- **Port 8888 in use** — stop existing Druid or change router port in `conf/druid/auto/`.
- **Fresh cluster state** — delete `var/` under the extracted distribution (see teardown skill).

## Related

- Stop or reset: use the `druid-local-teardown` skill.
- Backend-only IntelliJ debugging: `dev/intellij-setup.md`.
- Official build docs: `docs/development/build.md`.
