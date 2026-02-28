ExUnit.start(
  exclude: [:property, :benchmark, :edge_cases, :concurrent, :slow],
  timeout: 60_000
)

# Configure PropCheck for property-based testing
# PropCheck auto-starts when needed in newer versions, no explicit start required
if Code.ensure_loaded?(PropCheck) do
  Application.ensure_all_started(:propcheck)
end
