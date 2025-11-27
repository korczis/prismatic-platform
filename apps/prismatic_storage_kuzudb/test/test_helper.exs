# Exclude real_backend and integration tests by default
# Run with: mix test --include real_backend --include integration
ExUnit.start(exclude: [:real_backend, :integration, :benchmark])
