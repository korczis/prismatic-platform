# LAB ONLY. Prismatic-SHAPED fake worker — BATCH variant.
# Simulates: Oban-style batch drain (N fake items), structured JSON logs,
# Vault env secrets, graceful completion. NO real app, DB, queue, or crawler.
# NOTE: file() is evaluated by the nomad CLI at submission time — submit from
# the prismatic-fake-worker/ directory (run-jobs script does this).

job "prismatic-fake-worker-batch" {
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

    task "fake-worker" {
      driver = "raw_exec"

      vault {
        role = "nomad-workloads-worker-lab"
      }

      template {
        destination = "secrets/worker.env"
        env         = true
        data        = <<EOH
WORKER_QUEUE_TOKEN={{ with secret "kv/data/prismatic/lab/prismatic_worker/app" }}{{ .Data.data.queue_token }}{{ end }}
DATABASE_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.database_url }}{{ end }}
REDIS_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.redis_url }}{{ end }}
OLLAMA_BASE_URL={{ with secret "kv/data/prismatic/lab/shared/runtime" }}{{ .Data.data.ollama_base_url }}{{ end }}
EOH
      }

      # worker script embedded at submission time (CLI-side file())
      template {
        destination = "local/fake-worker.sh"
        perms       = "0755"
        left_delimiter  = "[["   # avoid clashing with the shell's ${} / printf %s
        right_delimiter = "]]"
        data            = file("scripts/fake-worker.sh")
      }

      env {
        FAKE_WORKER_MODE  = "batch"
        FAKE_WORKER_ITEMS = "5"
        FAKE_WORKER_QUEUE = "extraction"
      }

      config {
        command = "/bin/sh"
        args    = ["local/fake-worker.sh"]
      }

      kill_timeout = "10s"

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
