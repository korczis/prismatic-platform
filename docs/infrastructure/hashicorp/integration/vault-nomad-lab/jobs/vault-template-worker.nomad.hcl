# LAB ONLY. No production service. No real secrets.
# Proves: Vault kv-v2 -> Nomad workload identity -> template(env=true) -> task env.
# The task prints ONLY variable names/presence, never values.

job "vault-template-worker-lab" {
  region      = "lab"
  datacenters = ["lab"]
  type        = "batch"

  meta { lab_only = "true" }

  constraint {
    attribute = "${meta.lab}"
    value     = "true"
  }

  group "worker" {
    restart {
      attempts = 0
      mode     = "fail"
    }

    task "check-env" {
      driver = "raw_exec"

      vault {
        role = "nomad-workloads-worker-lab"
      }

      template {
        destination = "secrets/worker.env"
        env         = true

        data = <<EOH
WORKER_QUEUE_TOKEN={{ with secret "kv/data/prismatic/lab/prismatic_worker/app" }}{{ .Data.data.queue_token }}{{ end }}
DATABASE_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.database_url }}{{ end }}
REDIS_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.redis_url }}{{ end }}
OLLAMA_BASE_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.ollama_base_url }}{{ end }}
EOH
      }

      config {
        command = "/bin/sh"
        args = ["-c", "test -n \"$WORKER_QUEUE_TOKEN\" && test -n \"$DATABASE_URL\" && test -n \"$REDIS_URL\" && test -n \"$OLLAMA_BASE_URL\" && echo 'worker env keys present'"]
      }

      resources {
        cpu    = 50
        memory = 32
      }
    }
  }
}
