#!/usr/bin/env bash
# Start the LAB agent (foreground unless LAB_BACKGROUND=1). Loopback only.
source "$(dirname "$0")/lib.sh"
lab_guard_env
CONF_SRC="$(cd "$(dirname "$0")/../config" && pwd)/nomad-lab.hcl"

# refuse if ports busy (another agent, or something else entirely)
if ss -tln | grep -qE ':46(46|47|48)\s'; then
  echo "GUARD FAIL: ports 4646-4648 busy — refusing to start a second agent"; exit 1
fi

mkdir -p "$LAB_DATA_DIR/data"
sed "s|REPLACE_ME_HOME|$HOME|" "$CONF_SRC" > "$LAB_DATA_DIR/nomad-lab.hcl"

echo "starting lab agent (data_dir=$LAB_DATA_DIR/data, bind=127.0.0.1)"
if [[ "${LAB_BACKGROUND:-0}" == "1" ]]; then
  nohup nomad agent -config="$LAB_DATA_DIR/nomad-lab.hcl" > "$LAB_DATA_DIR/agent.log" 2>&1 &
  echo $! > "$LAB_DATA_DIR/agent.pid"
  lab_wait_agent
  lab_guard_agent
  nomad node status
else
  exec nomad agent -config="$LAB_DATA_DIR/nomad-lab.hcl"
fi
