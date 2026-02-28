# Temporary test exclusions for Charlie Squad investigation
# 
# Root cause: SystemCollector property tests spawn infinite processes (100ms intervals)
# creating resource exhaustion in test environment
#
# These tests need to be refactored to:
# 1. Use longer intervals (5000ms minimum)
# 2. Properly cleanup spawned processes
# 3. Disable os_mon in test environment

ExUnit.configure(exclude: [
  :slow,
  :integration,
  :end_to_end
])
