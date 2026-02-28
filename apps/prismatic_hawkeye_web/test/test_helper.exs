# Setup database sandbox for tests
Ecto.Adapters.SQL.Sandbox.mode(PrismaticHawkeye.Repo, :manual)

# Start the endpoint manually for tests
{:ok, _} = PrismaticHawkeyeWeb.Endpoint.start_link()

# Start ExUnit
ExUnit.start()
