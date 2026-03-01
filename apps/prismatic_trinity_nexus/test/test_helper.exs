ExUnit.start()

# Only configure Sandbox mode if Prismatic.Repo is available
if Code.ensure_loaded?(Prismatic.Repo) do
  Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
end
