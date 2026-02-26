ExUnit.start()

# Test configuration
Application.put_env(:prismatic_health, :test_mode, true)
Application.put_env(:prismatic_health, :environment, :test)