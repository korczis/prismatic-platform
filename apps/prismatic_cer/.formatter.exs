# Used by "mix format" (#2116).
#
# Until this file existed, the umbrella root's `subdirectories: ["apps/*"]`
# skipped prismatic_cer entirely, so `mix format --check-formatted` never read
# a single cer file. The formatter is introduced progressively: `inputs` lists
# only the paths that have already been formatted, so the check stays green
# after every merge. Widen it one batch at a time, formatting the files in the
# same commit.
#
# No plugins and no `import_deps`: Quokka lives only in the root .formatter.exs,
# and :ecto is not a direct dependency of this app.
#
# Files still to come (see #2116):
# - lib/mix/tasks/cer.{audit,benchmark,demo,demo.playbook,report,screen,
#   upload_reports,vet}.ex, monitoring/jobs/*.ex, monitoring/worker.ex and
#   storage/*.ex have no test file at the path TACH expects
#   (test/<same path>_test.exs), so the pre-commit doctrine check blocks any
#   commit that touches them. Each joins together with its test.
# - osint/legal_economic_risk.ex and osint/supplier_risk.ex: a peer branch
#   (cer-vetting-followups) is still changing them.
[
  inputs: [
    ".formatter.exs",
    "lib/mix/tasks/cer.list.ex",
    "lib/mix/tasks/cer.open.ex",
    "lib/mix/tasks/cer.show.ex",
    "lib/mix/tasks/cer.upload.ex",
    "lib/prismatic_cer/beneficial_ownership.ex",
    "lib/prismatic_cer/monitoring/alert_aggregator.ex",
    "lib/prismatic_cer/monitoring/health.ex",
    "lib/prismatic_cer/monitoring/registry_poller.ex",
    "lib/prismatic_cer/monitoring/supervisor.ex",
    "lib/prismatic_cer/monitoring/webhook_delivery.ex",
    "lib/prismatic_cer/osint/digital_profile.ex",
    "lib/prismatic_cer/osint/technical_security.ex"
  ]
]
