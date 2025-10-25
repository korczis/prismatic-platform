ExUnit.start()

# Configure test environment
Application.put_env(:prismatic_core, :environment, :test)

# Configure Logger to include metadata in output for testing
Logger.configure(level: :debug)
Logger.configure_backend(:console,
  format: {PrismaticCore.TestLogFormatter, :format},
  metadata: :all
)
