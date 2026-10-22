# Used by "mix format" (#2116).
#
# Until this file existed, the umbrella root's `subdirectories: ["apps/*"]`
# skipped prismatic_cer entirely, so `mix format --check-formatted` never read
# a single cer file. The formatter is introduced progressively: `inputs` lists
# only the paths that have already been formatted, so the check stays green
# after every merge. Widen it one batch at a time, formatting the files in the
# same commit. A whole directory joins as a glob once every file in it is
# formatted; until then its files are listed one by one.
#
# Coverage is an allow-list: under lib/ only lib/prismatic_cer/{demo,
# intelligence,schema} are globbed. A new lib file anywhere else is not
# checked until it is listed here, so list it in the commit that adds it.
#
# No plugins and no `import_deps`: Quokka lives only in the root .formatter.exs,
# and :ecto is not a direct dependency of this app.
#
# Files still to come (see #2116):
# - lib/mix/tasks/cer.{audit,benchmark,demo,demo.playbook,report,screen,
#   upload_reports,vet}.ex, monitoring/jobs/*.ex, monitoring/worker.ex,
#   storage/*.ex, benchmark/telemetry_reporter.ex, risk/calculator.ex and
#   lib/prismatic_cer/{compliance_config,demo,legal_forms,monitoring,report,
#   reports,risk,sales_pitch,telemetry}.ex have no test file at the path TACH
#   expects (test/<same path>_test.exs), so the pre-commit doctrine check
#   blocks any commit that touches them (MISSING_TEST). Each joins together
#   with its test.
# - lib/prismatic_cer/{cache,sanctions_v2,screening,tax_authority,vetting}.ex,
#   osint/{legal_economic_risk,supplier_risk}.ex and
#   test/prismatic_cer/osint/{legal_economic_risk_unchecked_sources,
#   supplier_risk,supplier_risk_unchecked_sources}_test.exs: the B31 branches
#   (cer-vetting-followups, #2142) were changing them when this batch was cut.
#   They join in a later batch, formatted against main.
# - The top-level test/prismatic_cer/*_test.exs files and test/prismatic_cer/demo.
[
  inputs: [
    ".formatter.exs",
    "lib/prismatic_cer.ex",
    "lib/mix/tasks/cer.list.ex",
    "lib/mix/tasks/cer.open.ex",
    "lib/mix/tasks/cer.show.ex",
    "lib/mix/tasks/cer.upload.ex",
    "lib/prismatic_cer/application.ex",
    "lib/prismatic_cer/beneficial_ownership.ex",
    "lib/prismatic_cer/demo_data.ex",
    "lib/prismatic_cer/minimal_vetting.ex",
    "lib/prismatic_cer/nominee_risk.ex",
    "lib/prismatic_cer/repo.ex",
    "lib/prismatic_cer/report_builder.ex",
    "lib/prismatic_cer/report_builder_mvp.ex",
    "lib/prismatic_cer/report_uploader.ex",
    "lib/prismatic_cer/reporting.ex",
    "lib/prismatic_cer/sanctions.ex",
    "lib/prismatic_cer/ubo_intelligence.ex",
    "lib/prismatic_cer/demo/**/*.{ex,exs}",
    "lib/prismatic_cer/intelligence/**/*.{ex,exs}",
    "lib/prismatic_cer/schema/**/*.{ex,exs}",
    "lib/prismatic_cer/monitoring/alert_aggregator.ex",
    "lib/prismatic_cer/monitoring/health.ex",
    "lib/prismatic_cer/monitoring/registry_poller.ex",
    "lib/prismatic_cer/monitoring/supervisor.ex",
    "lib/prismatic_cer/monitoring/webhook_delivery.ex",
    "lib/prismatic_cer/osint/digital_profile.ex",
    "lib/prismatic_cer/osint/technical_security.ex",
    "test/mix/**/*.{ex,exs}",
    "test/support/**/*.{ex,exs}",
    "test/prismatic_cer/api/**/*.{ex,exs}",
    "test/prismatic_cer/integration/**/*.{ex,exs}",
    "test/prismatic_cer/intelligence/**/*.{ex,exs}",
    "test/prismatic_cer/monitoring/**/*.{ex,exs}",
    "test/prismatic_cer/schema/**/*.{ex,exs}",
    "test/prismatic_cer/osint/digital_profile_test.exs",
    "test/prismatic_cer/osint/legal_economic_risk_test.exs",
    "test/prismatic_cer/osint/technical_security_test.exs"
  ]
]
