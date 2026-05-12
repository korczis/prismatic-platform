import Config

# ============================================================================
# AUTO-START GATING (TEST ENV)
# ============================================================================
# Apps below default to opt-in (auto_start: false) in dev/prod via their
# Application.start/2 — explicit `auto_start: true` here keeps test suites
# finding the supervisors they expect.

config :prismatic_api, :auto_start, true

config :prismatic_hawkeye, :auto_start, true

config :prismatic_hawkeye_web, :auto_start, true

# Disable prismatic_osint_core auto-start in tests: it unconditionally starts
# `Phoenix.PubSub` named `Prismatic.PubSub`, which clashes with the conditional
# start in `prismatic` core app (see apps/prismatic/lib/prismatic/application.ex
# :386). Pre-existing umbrella-level conflict; this opt-out is the least
# invasive workaround until both apps converge on the conditional pattern.
config :prismatic_osint_core, :auto_start, false

config :prismatic_perimeter_web, :auto_start, true

config :sparkline, :auto_start, true
