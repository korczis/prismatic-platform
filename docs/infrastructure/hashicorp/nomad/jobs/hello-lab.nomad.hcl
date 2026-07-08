# LAB-ONLY fake workload. No ports, no volumes, no secrets, no services.
# Proves: job submit -> schedule -> run -> logs -> complete -> GC.
# Constraint pins it to the lab node so it can never be scheduled elsewhere
# even if this spec is submitted to a bigger cluster by mistake.

job "hello-lab" {
  region      = "lab"
  datacenters = ["lab"]
  type        = "batch"

  meta {
    lab_only = "true"
  }

  constraint {
    attribute = "${meta.lab}"
    value     = "true"
  }

  group "hello" {
    count = 1

    restart {
      attempts = 0
      mode     = "fail"
    }

    task "say-hello" {
      driver = "raw_exec"

      config {
        command = "/bin/sh"
        args    = ["-c", "echo \"hello from nomad lab on $(hostname) at $(date -Is)\"; sleep 2; echo 'FAKE_WORKLOAD_DONE'"]
      }

      resources {
        cpu    = 50
        memory = 32
      }
    }
  }
}
