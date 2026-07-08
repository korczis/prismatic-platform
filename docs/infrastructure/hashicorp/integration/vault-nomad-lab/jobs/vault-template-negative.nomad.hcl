# LAB ONLY. NEGATIVE TEST — this job is EXPECTED TO FAIL.
# The task's Vault role maps to nomad-workload-negative-lab, which may read
# only kv/.../negative_test/*. The template asks for the worker secret ->
# Vault returns permission denied -> template hook fails the task.
# Failure IS the pass condition (evaluated by vault-nomad-lab-test.sh).

job "vault-template-negative-lab" {
  region      = "lab"
  datacenters = ["lab"]
  type        = "batch"

  meta { lab_only = "true" }

  constraint {
    attribute = "${meta.lab}"
    value     = "true"
  }

  group "negative" {
    restart {
      attempts = 0
      mode     = "fail"
    }

    task "must-fail" {
      driver = "raw_exec"

      vault {
        role = "nomad-workloads-negative-lab"
      }

      template {
        destination = "secrets/forbidden.env"
        env         = true

        # vault_grace/retry: rely on Nomad default handling of 403 (fatal).
        data = <<EOH
FORBIDDEN={{ with secret "kv/data/prismatic/lab/prismatic_worker/app" }}{{ .Data.data.queue_token }}{{ end }}
EOH
      }

      config {
        command = "/bin/sh"
        args    = ["-c", "echo 'NEGATIVE-TEST-BREACH: task should never start'; exit 1"]
      }

      resources {
        cpu    = 50
        memory = 32
      }
    }
  }
}
