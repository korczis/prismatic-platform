# Ensure required applications are started.
# Guard against startup failures in test isolation.
for app <- [:prismatic_osint_core, :prismatic_osint_eu_institutions] do
  case Application.ensure_all_started(app) do
    {:ok, _} -> :ok
    {:error, _} -> :ok
  end
end

ExUnit.start()
