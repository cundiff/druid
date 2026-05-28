#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one or more
# contributor license agreements. See the NOTICE file distributed with
# this work for additional information regarding copyright ownership.
# The ASF licenses this file to you under the Apache License, Version 2.0.

set -euo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

RESET_STATE=0
KEEP_CONSOLE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --reset-state) RESET_STATE=1; shift ;;
    --keep-console) KEEP_CONSOLE=1; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

log() { echo "[druid-local-teardown] $*"; }

kill_pid_file() {
  local file="$1"
  local label="$2"
  if [[ -f "$file" ]]; then
    local pid
    pid="$(<"$file")"
    if kill "$pid" 2>/dev/null; then
      log "Stopped $label (pid $pid)"
    fi
    rm -f "$file"
  fi
}

kill_pid_file "$ROOT/.druid-local.pid" "Druid start-druid"
kill_pid_file "$ROOT/web-console/.druid.pid" "Druid (web-console script)"

if [[ "$KEEP_CONSOLE" -eq 0 ]]; then
  kill_pid_file "$ROOT/.druid-console.pid" "web console dev server"
fi

# start-druid supervises child services; killing the supervisor tree helps when PID files are stale.
if command -v pkill >/dev/null 2>&1; then
  pkill -f "$ROOT/distribution/target/apache-druid-.*/bin/start-druid" 2>/dev/null || true
  pkill -f "$ROOT/distribution/target/apache-druid-.*/bin/run-druid" 2>/dev/null || true
  pkill -f "$ROOT/distribution/target/apache-druid-.*/bin/run-zk" 2>/dev/null || true
  if [[ "$KEEP_CONSOLE" -eq 0 ]]; then
    pkill -f "webpack serve" 2>/dev/null || true
  fi
fi

sleep 2

if curl -sf http://localhost:8888/status >/dev/null 2>&1; then
  log "WARNING: Druid still responding on port 8888; check for remaining Java processes"
else
  log "Druid stopped (port 8888 free)"
fi

if [[ "$KEEP_CONSOLE" -eq 0 ]]; then
  if curl -sf http://localhost:18081/unified-console.html >/dev/null 2>&1; then
    log "WARNING: Web console still responding on port 18081"
  else
    log "Web console stopped (port 18081 free)"
  fi
fi

if [[ "$RESET_STATE" -eq 1 ]]; then
  if command -v mvn >/dev/null 2>&1; then
    VERSION="$(mvn -q -DforceStdout help:evaluate -Dexpression=project.version 2>/dev/null || true)"
  else
    VERSION=""
  fi
  if [[ -n "$VERSION" ]]; then
    VAR_DIR="$ROOT/distribution/target/apache-druid-${VERSION}/var"
    if [[ -d "$VAR_DIR" ]]; then
      rm -rf "$VAR_DIR"
      log "Removed cluster state: $VAR_DIR"
    fi
  else
    for var_dir in "$ROOT"/distribution/target/apache-druid-*/var; do
      [[ -d "$var_dir" ]] || continue
      rm -rf "$var_dir"
      log "Removed cluster state: $var_dir"
    done
  fi
fi

log "Done."
