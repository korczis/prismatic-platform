# Ensure required applications are started for testing
Application.ensure_all_started(:bypass)

ExUnit.start(exclude: [:integration, :real_backend, :requires_docker])
