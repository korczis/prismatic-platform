# Ensure application is started before running tests
# This ensures TenantRegistry and other critical services are available
case :application.ensure_all_started(:prismatic_perimeter_web) do
  {:ok, _started} ->
    :ok

  {:error, {:already_started, :prismatic_perimeter_web}} ->
    :ok

  {:error, reason} ->
    IO.puts("ERROR: Failed to start :prismatic_perimeter_web application: #{inspect(reason)}")
    System.halt(1)
end

ExUnit.start()

# Set up Ecto SQL Sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(PerimeterStandalone.Repo, :manual)

# Configure Mox for testing
Mox.defmock(PrismaticPerimeterWeb.MockAttackSurface, for: PrismaticPerimeterWeb.AttackSurface.MonitorBehaviour)
Mox.defmock(PrismaticPerimeterWeb.MockThreatIntel, for: PrismaticPerimeterWeb.ThreatIntelligence.AggregatorBehaviour)

# Load test support modules
Code.require_file("support/property_generators.ex", __DIR__)
