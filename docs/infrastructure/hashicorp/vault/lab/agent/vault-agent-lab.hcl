# Vault Agent LAB config — approle auto-auth + one-shot env rendering.
# Paths are resolved relative to LAB_RUNTIME_DIR by 04-agent-demo.sh via env
# substitution; this file is the template committed to git (no secrets).

pid_file = "LAB_RUNTIME_DIR/agent.pid"

vault {
  address = "http://127.0.0.1:8200"
}

# Render once and exit — CI-style validation. The long-running prod agent
# would drop exit_after_auth and add a supervisor unit.
exit_after_auth = true

auto_auth {
  method "approle" {
    config = {
      role_id_file_path                   = "LAB_RUNTIME_DIR/role_id"
      secret_id_file_path                 = "LAB_RUNTIME_DIR/secret_id"
      remove_secret_id_file_after_reading = true
    }
  }
  sink "file" {
    config = { path = "LAB_RUNTIME_DIR/agent-token" }
  }
}

template {
  source      = "AGENT_DIR/prismatic-lab.env.ctmpl"
  destination = "LAB_RUNTIME_DIR/prismatic-lab.env"
  perms       = "0600"
}
