# LAB ONLY. Prismatic-SHAPED fake worker — SERVICE variant.
# Simulates: long-running Oban worker (continuous fake items), heartbeat
# health file (stand-in for /api/v1/health), graceful SIGTERM drain,
# restart-on-failure policy. NO real app, DB, queue, or crawler.

job "prismatic-fake-worker-service" {
  region      = "lab"
  datacenters = ["lab"]
  type        = "service"

  meta { lab_only = "true" }

  constraint {
    attribute = "${meta.lab}"
    value     = "true"
  }

  group "worker" {
    count = 1

    # restart behavior under test: crash -> local restart (delay 5s)
    restart {
      attempts = 2
      interval = "5m"
      delay    = "5s"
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

      template {
        destination     = "local/fake-worker.sh"
        perms           = "0755"
        left_delimiter  = "[["
        right_delimiter = "]]"
        data            = file("scripts/fake-worker.sh")
      }

      env {
        FAKE_WORKER_MODE  = "service"
        FAKE_WORKER_QUEUE = "discovery"
      }

      config {
        command = "/bin/sh"
        args    = ["local/fake-worker.sh"]
      }

      # graceful drain window (SIGINT -> script traps -> exit 0)
      kill_timeout = "10s"

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
