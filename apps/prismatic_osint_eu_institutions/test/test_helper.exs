# Ensure required applications are started
Application.ensure_all_started(:prismatic_osint_core)
Application.ensure_all_started(:prismatic_osint_eu_institutions)

ExUnit.start()
