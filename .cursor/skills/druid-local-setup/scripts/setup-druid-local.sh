#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one or more
# contributor license agreements. See the NOTICE file distributed with
# this work for additional information regarding copyright ownership.
# The ASF licenses this file to you under the Apache License, Version 2.0.

set -euo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

SKIP_BUILD=0
NO_CONSOLE=0
MEMORY="8g"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-build) SKIP_BUILD=1; shift ;;
    --no-console) NO_CONSOLE=1; shift ;;
    --memory) MEMORY="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [[ -z "${JAVA_HOME:-}" ]] && command -v /usr/libexec/java_home >/dev/null 2>&1; then
  export JAVA_HOME="$(/usr/libexec/java_home 2>/dev/null || true)"
fi
export PYTHONPATH="${PYTHONPATH:-$HOME/Library/Python/3.9/lib/python/site-packages}"
export DRUID_SKIP_JAVA_CHECK="${DRUID_SKIP_JAVA_CHECK:-1}"

log() { echo "[druid-local-setup] $*"; }
die() { log "ERROR: $*"; exit 1; }

command -v mvn >/dev/null 2>&1 || die "Maven not found. Install with: brew install maven"
command -v python3 >/dev/null 2>&1 || die "Python 3 not found"
python3 -c "import yaml" 2>/dev/null || die "pyyaml not found. Install with: pip3 install pyyaml"

VERSION="$(mvn -q -DforceStdout help:evaluate -Dexpression=project.version)"
DIST_DIR="$ROOT/distribution/target/apache-druid-${VERSION}"
TARBALL="$ROOT/distribution/target/apache-druid-${VERSION}-bin.tar.gz"

if [[ "$SKIP_BUILD" -eq 0 ]]; then
  log "Building distribution (this may take several minutes)..."
  if ! mvn clean install -Pdist -T1C -DskipTests -Dweb.console.skip=true \
    -Dforbiddenapis.skip=true -Dcheckstyle.skip=true -Dpmd.skip=true \
    -Dmaven.javadoc.skip=true -Denforcer.skip=true; then
    log "Full build failed; resuming from distribution module..."
    mvn install -rf :distribution -Pdist -T1C -DskipTests -Dweb.console.skip=true \
      -Dforbiddenapis.skip=true -Dcheckstyle.skip=true -Dpmd.skip=true \
      -Dmaven.javadoc.skip=true -Denforcer.skip=true
  fi
else
  [[ -f "$TARBALL" ]] || die "No tarball at $TARBALL (run without --skip-build)"
fi

if [[ ! -d "$DIST_DIR/bin" ]]; then
  log "Extracting $TARBALL"
  tar xzf "$TARBALL" -C "$ROOT/distribution/target"
fi

mkdir -p "$DIST_DIR/log"

if curl -sf http://localhost:8888/status >/dev/null 2>&1; then
  log "Druid already responding on http://localhost:8888"
else
  log "Starting Druid with -m $MEMORY"
  (
    cd "$DIST_DIR"
    ./bin/start-druid -m "$MEMORY" 2>&1 | tee log/start-druid.log
  ) &
  DRUID_PID=$!
  echo "$DRUID_PID" > "$ROOT/.druid-local.pid"

  for _ in $(seq 1 40); do
    if curl -sf http://localhost:8888/proxy/coordinator/status >/dev/null 2>&1; then
      log "Coordinator ready"
      break
    fi
    sleep 3
  done
  curl -sf http://localhost:8888/status >/dev/null 2>&1 || die "Druid did not become ready; check $DIST_DIR/log/"
fi

if [[ "$NO_CONSOLE" -eq 0 ]]; then
  if curl -sf http://localhost:18081/unified-console.html >/dev/null 2>&1; then
    log "Web console already running at http://localhost:18081/unified-console.html"
  elif command -v npm >/dev/null 2>&1; then
    log "Starting web console dev server..."
    (
      cd "$ROOT/web-console"
      [[ -d node_modules ]] || npm install
      npm run compile
      npm start
    ) &
    echo "$!" > "$ROOT/.druid-console.pid"
    for _ in $(seq 1 30); do
      if curl -sf http://localhost:18081/unified-console.html >/dev/null 2>&1; then
        break
      fi
      sleep 2
    done
  else
    log "npm not found; skip web console or install Node.js"
  fi
fi

log "Done."
log "  API:      http://localhost:8888"
log "  Console:  http://localhost:18081/unified-console.html"
log "  Logs:     $DIST_DIR/log/"
log "  Teardown: $ROOT/.cursor/skills/druid-local-teardown/scripts/teardown-druid-local.sh"
