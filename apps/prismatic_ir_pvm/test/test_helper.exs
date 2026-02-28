# ExUnit starts here first
ExUnit.start()

# Start the application after ExUnit loads the test environment
# Note: Repo is not started automatically in test env (see application.ex)
{:ok, _} = Application.ensure_all_started(:prismatic_ir_pvm)

# Start Finch for Req HTTP client (used by LLM clients) if not already started
case GenServer.whereis(Req.Finch) do
  nil -> {:ok, _} = Finch.start_link(name: Req.Finch)
  _pid -> :ok
end

# Now start the Repo manually with test configuration
{:ok, _} = PrismaticIrPvm.Repo.start_link()

# Set up Ecto sandbox for database tests
Ecto.Adapters.SQL.Sandbox.mode(PrismaticIrPvm.Repo, :manual)
