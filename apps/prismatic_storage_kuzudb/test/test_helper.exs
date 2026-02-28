# Exclude tests that require external services by default
# Run with: mix test --include external_db --include integration
ExUnit.start(exclude: [:real_backend, :integration, :benchmark, :external_db])
