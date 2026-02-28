# Test configuration for PrismaticTracking
ExUnit.start(exclude: [:skip])

# Ensure the application is started for tests that need GenServer processes
{:ok, _} = Application.ensure_all_started(:prismatic_tracking)
