ExUnit.start()

# Ensure telemetry is available for monitoring tests
case Application.ensure_all_started(:telemetry) do
  {:ok, _} -> :ok
  {:error, _} -> :ok
end
