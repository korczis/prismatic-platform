# Ensure application is started before running tests
# This ensures TenantRegistry and other critical services are available
case :application.ensure_all_started(:prismatic_perimeter) do
  {:ok, _started} ->
    :ok

  {:error, {:already_started, :prismatic_perimeter}} ->
    :ok

  {:error, reason} ->
    IO.puts("ERROR: Failed to start :prismatic_perimeter application: #{inspect(reason)}")
    System.halt(1)
end

ExUnit.start()

# Configure Mox for testing
Mox.defmock(PrismaticPerimeter.MockAttackSurface, for: PrismaticPerimeter.AttackSurface.MonitorBehaviour)
Mox.defmock(PrismaticPerimeter.MockThreatIntel, for: PrismaticPerimeter.ThreatIntelligence.AggregatorBehaviour)

# Load test support modules
Code.require_file("support/property_generators.ex", __DIR__)
