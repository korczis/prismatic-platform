# DEV ONLY. Runs the REAL prismatic_worker prod release (G2 tarball) under Nomad
# as a BOUNDED boot-smoke: `bin/prismatic_worker eval` boots the release through
# runtime.exs (pulling the 4 fail-closed secrets from the DEV Vault via workload
# identity), prints BOOT_OK, and exits. It does NOT start a long-running worker
# and does NOT connect to a real database (eval loads apps, does not start them).
#
# This is the G4 proof; a real workload (G1) additionally needs G6 (node) + G7
# (backup drill) and would be type=service, not this bounded eval.

variable "worker_bin" {
  type        = string
  description = "Absolute path to _build/prod/rel/prismatic_worker/bin/prismatic_worker"
}

job "prismatic-worker-bootsmoke" {
  region      = "dev"
  datacenters = ["dev"]
  type        = "batch"

  meta { dev_only = "true" }

  constraint {
    attribute = "${meta.dev}"
    value     = "true"
  }

  group "worker" {
    restart {
      attempts = 0
      mode     = "fail"
    }

    task "boot-smoke" {
      driver = "raw_exec"

      vault {
        role = "nomad-workloads-worker-dev"
      }

      # 4 fail-closed boot secrets + runtime creds, from the DEV Vault.
      template {
        destination = "secrets/worker.env"
        env         = true
        data        = <<EOH
RELEASE_COOKIE=dev_fake_cookie
MIX_ENV=prod
{{ with secret "kv/data/prismatic/dev/shared/phoenix" -}}
MCP_TOKEN={{ .Data.data.mcp_token }}
JWT_SECRET={{ .Data.data.jwt_secret }}
SECRET_KEY_BASE={{ .Data.data.secret_key_base }}
LIVE_VIEW_SIGNING_SALT={{ .Data.data.live_view_signing_salt }}
{{- end }}
{{ with secret "kv/data/prismatic/dev/shared/runtime" -}}
DATABASE_URL={{ .Data.data.database_url }}
REDIS_URL={{ .Data.data.redis_url }}
OLLAMA_BASE_URL={{ .Data.data.ollama_base_url }}
{{- end }}
EOH
      }

      config {
        command = var.worker_bin
        # eval boots the release (config providers run, apps load) then exits.
        # Prints BOOT_OK with crawler vsn and confirms web is absent — never logs secrets.
        args = ["eval", "IO.puts(\"BOOT_OK crawler=\" <> to_string(Application.spec(:prismatic_crawler, :vsn)) <> \" web_absent=\" <> to_string(Application.spec(:prismatic_web, :vsn) == nil))"]
      }

      # graceful stop pattern for the future service variant
      kill_signal  = "SIGTERM"
      kill_timeout = "15s"

      resources {
        cpu    = 500
        memory = 512
      }
    }
  }
}
