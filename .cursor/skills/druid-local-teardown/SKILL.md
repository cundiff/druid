---
name: druid-local-teardown
description: Stops the local Apache Druid cluster, web console dev server, and optionally resets cluster state. Use when the user asks to stop Druid, tear down local dev, shut down the cluster, or reset to a fresh instance.
---

# Druid local teardown

Stop background Druid and web console processes started during local setup, and optionally wipe persisted cluster state.

## Quick start

From the repository root:

```bash
./.cursor/skills/druid-local-teardown/scripts/teardown-druid-local.sh
```

Options:

- `--reset-state` — delete `var/` under the extracted distribution (fresh cluster on next start)
- `--keep-console` — leave the web console dev server running

## What gets stopped

1. **Druid cluster** — processes from `./bin/start-druid` (router, broker, coordinator-overlord, historical, middleManager, embedded ZK)
2. **PID files** — `.druid-local.pid`, `.druid-console.pid`, `web-console/.druid.pid` if present
3. **Fallback** — processes matching `apache-druid-*-SNAPSHOT` or `run-druid` under this repo's `distribution/target/`

## Manual teardown

### Foreground `start-druid`

If Druid runs in a foreground terminal, press **Ctrl+C** in that terminal.

### Background processes

```bash
# If setup script wrote PID files at repo root:
kill "$(cat .druid-local.pid)" 2>/dev/null || true
kill "$(cat .druid-console.pid)" 2>/dev/null || true
rm -f .druid-local.pid .druid-console.pid

# Web-console helper PID file:
rm -f web-console/.druid.pid
```

### Kill by pattern (when PID files are missing)

```bash
pkill -f "distribution/target/apache-druid-.*/bin/start-druid" || true
pkill -f "distribution/target/apache-druid-.*/bin/run-druid" || true
pkill -f "distribution/target/apache-druid-.*/bin/run-zk" || true
pkill -f "webpack serve" || true   # web-console dev server only
```

Verify ports are free:

```bash
curl -sf http://localhost:8888/status && echo "still running" || echo "Druid stopped"
curl -sf http://localhost:18081/unified-console.html && echo "console still running" || echo "console stopped"
```

## Reset cluster state

Druid persists metadata and segments under `var/` in the extracted distribution. Delete it for a clean slate (as in the official quickstart):

```bash
VERSION=$(mvn -q -DforceStdout help:evaluate -Dexpression=project.version)
rm -rf "distribution/target/apache-druid-${VERSION}/var"
```

Next `./bin/start-druid` starts an empty cluster.

## Related

- Start again: use the `druid-local-setup` skill.
