ExUnit.start(
  exclude: [:property, :benchmark, :edge_cases, :concurrent, :slow],
  timeout: 60_000
)

# Configure PropCheck for property-based testing
if Code.ensure_loaded?(PropCheck) do
  PropCheck.start()
end
