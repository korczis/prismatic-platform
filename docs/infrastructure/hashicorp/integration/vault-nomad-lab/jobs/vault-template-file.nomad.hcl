# LAB ONLY. No production service. No real secrets.
# Proves: Vault kv-v2 -> template -> rendered FILE in the task secrets dir.
# The task checks existence + perms only, never prints file content.

job "vault-template-file-lab" {
  region      = "lab"
  datacenters = ["lab"]
  type        = "batch"

  meta { lab_only = "true" }

  constraint {
    attribute = "${meta.lab}"
    value     = "true"
  }

  group "file" {
    restart {
      attempts = 0
      mode     = "fail"
    }

    task "check-file" {
      driver = "raw_exec"

      vault {
        role = "nomad-workloads-worker-lab"
      }

      template {
        destination = "secrets/generated-worker-config.env"
        perms       = "0400"

        data = <<EOH
WORKER_QUEUE_TOKEN={{ with secret "kv/data/prismatic/lab/prismatic_worker/app" }}{{ .Data.data.queue_token }}{{ end }}
DATABASE_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.database_url }}{{ end }}
EOH
      }

      config {
        command = "/bin/sh"
        args = ["-c", "test -s \"$NOMAD_SECRETS_DIR/generated-worker-config.env\" && echo 'generated secret file exists'"]
      }

      resources {
        cpu    = 50
        memory = 32
      }
    }
  }
}
