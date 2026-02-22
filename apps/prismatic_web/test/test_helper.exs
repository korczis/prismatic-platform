alias PrismaticWeb.SdkPlaygroundMocks.ApiClientBehavior
alias PrismaticWeb.SdkPlaygroundMocks.AuthManagerBehavior
alias PrismaticWeb.SdkPlaygroundMocks.CircuitBreakerMonitorBehavior
alias PrismaticWeb.SdkPlaygroundMocks.CodeGeneratorBehavior
alias PrismaticWeb.SdkPlaygroundMocks.ErrorAnalyzerBehavior
alias PrismaticWeb.SdkPlaygroundMocks.PerformanceTrackerBehavior
alias PrismaticWeb.SdkPlaygroundMocks.WebSocketManagerBehavior
# Start applications to ensure Repos and GenServers are available
IO.puts("Starting :prismatic_claude application...")

case Application.ensure_all_started(:prismatic_claude) do
  {:ok, apps} ->
    IO.puts("✓ Started :prismatic_claude and dependencies: #{inspect(apps)}")

  {:error, reason} ->
    IO.puts("✗ Failed to start :prismatic_claude: #{inspect(reason)}")
end

IO.puts("Starting :prismatic application...")

case Application.ensure_all_started(:prismatic) do
  {:ok, apps} ->
    IO.puts("✓ Started :prismatic and dependencies: #{inspect(apps)}")

  {:error, reason} ->
    IO.puts("✗ Failed to start :prismatic: #{inspect(reason)}")
end

IO.puts("Starting :prismatic_web application...")

case Application.ensure_all_started(:prismatic_web) do
  {:ok, apps} ->
    IO.puts("✓ Started :prismatic_web and dependencies: #{inspect(apps)}")

  {:error, reason} ->
    IO.puts("✗ Failed to start :prismatic_web: #{inspect(reason)}")
end

# Verify biological systems are running
IO.puts("\nVerifying biological systems GenServers...")
IO.puts("  NutrientFlow: #{inspect(Process.whereis(PrismaticClaude.NutrientFlow))}")
IO.puts("  Energy: #{inspect(Process.whereis(PrismaticClaude.Energy))}")
IO.puts("  Symbiosis: #{inspect(Process.whereis(PrismaticClaude.Symbiosis))}")

# Configure ExUnit
ExUnit.start()

# Configure Wallaby for E2E tests (optional - only if chromedriver is available)
case Application.ensure_all_started(:wallaby) do
  {:ok, _} ->
    IO.puts("✓ Wallaby started successfully")

  {:error, reason} ->
    IO.puts("⚠ Wallaby not available (chromedriver may be missing): #{inspect(reason)}")
    IO.puts("  E2E tests requiring Wallaby will be skipped")
end

# Configure Mox for mocking
Mox.defmock(PrismaticWeb.Test.AgentRegistryMock, for: PrismaticWeb.Test.AgentRegistryBehavior)

# Perimeter API mocks
Mox.defmock(PrismaticWeb.Test.PerimeterMock, for: PrismaticWeb.Test.PerimeterBehaviour)
Mox.defmock(PrismaticWeb.Test.ExposureAnalyzerMock, for: PrismaticWeb.Test.ExposureAnalyzerBehaviour)
Mox.defmock(PrismaticWeb.Test.CVEInferenceMock, for: PrismaticWeb.Test.CVEInferenceBehaviour)
Mox.defmock(PrismaticWeb.Test.BreachDetectorMock, for: PrismaticWeb.Test.BreachDetectorBehaviour)
Mox.defmock(PrismaticWeb.Test.RemediationRecommenderMock, for: PrismaticWeb.Test.RemediationRecommenderBehaviour)
Mox.defmock(PrismaticWeb.Test.AuditExporterMock, for: PrismaticWeb.Test.AuditExporterBehaviour)

# Define stubs for MCP modules used in LiveView tests
# These allow tests to use expect/stub without requiring full behavior implementations
Mox.defmock(Prismatic.MCP.Tools.BlackboardMock, for: Prismatic.MCP.Tools.BlackboardBehavior)
Mox.defmock(Prismatic.MCP.ServerMock, for: Prismatic.MCP.ServerBehavior)
Mox.defmock(PrismaticClaude.McpAutoLoaderMock, for: PrismaticClaude.McpAutoLoaderBehavior)
Mox.defmock(Prismatic.MCP.ExecutionHistoryMock, for: Prismatic.MCP.ExecutionHistoryBehavior)

# Define Vetting mock for CER tests
defmodule PrismaticCer.VettingBehavior do
  @moduledoc false
  @callback get_vetting_by_id(String.t()) :: {:ok, map()} | {:error, atom()}
end

Mox.defmock(PrismaticCer.Vetting.Mock, for: PrismaticCer.VettingBehavior)

# SDK Playground mocks
Mox.defmock(ApiClientMock, for: ApiClientBehavior)
Mox.defmock(CodeGeneratorMock, for: CodeGeneratorBehavior)
Mox.defmock(AuthManagerMock, for: AuthManagerBehavior)
Mox.defmock(WebSocketManagerMock, for: WebSocketManagerBehavior)
Mox.defmock(CircuitBreakerMonitorMock, for: CircuitBreakerMonitorBehavior)
Mox.defmock(PerformanceTrackerMock, for: PerformanceTrackerBehavior)
Mox.defmock(ErrorAnalyzerMock, for: ErrorAnalyzerBehavior)

# Define Investigations behavior and mock for controller tests
defmodule PrismaticWeb.Contexts.InvestigationsBehavior do
  @moduledoc false

  @callback list_investigations(keyword()) :: list()
  @callback get_investigation!(String.t()) :: map()
  @callback get_investigation(String.t()) :: {:ok, map()} | {:error, atom()}
  @callback create_investigation(map()) :: {:ok, map()} | {:error, any()}
  @callback update_investigation(map(), map()) :: {:ok, map()} | {:error, any()}
  @callback delete_investigation(map()) :: {:ok, map()} | {:error, any()}
  @callback search_investigations(String.t(), keyword()) :: list()
end

# Define mock behaviors for contexts used in auto-generated tests
defmodule PrismaticWeb.Contexts.AgentRegistryBehavior do
  @moduledoc false
  @callback get_agent_stats() :: map()
  @callback list_agents(keyword()) :: list()
end

defmodule PrismaticWeb.Contexts.OsintBehavior do
  @moduledoc false
  @callback get_system_stats() :: map()
  @callback list_reports(keyword()) :: list()
end

defmodule PrismaticWeb.Contexts.FraudInvestigationBehavior do
  @moduledoc false
  @callback list_investigations(keyword()) :: list()
  @callback create_investigation(map()) :: {:ok, map()} | {:error, any()}
end

defmodule PrismaticWeb.Contexts.InvestigationPlatformBehavior do
  @moduledoc false
  @callback get_platform_stats() :: map()
  @callback list_cases(keyword()) :: list()
end

# Create mocks for context modules - these can be used in tests with expect/4
Mox.defmock(PrismaticWeb.Contexts.AgentRegistryMock, for: PrismaticWeb.Contexts.AgentRegistryBehavior)
Mox.defmock(PrismaticWeb.Contexts.OsintMock, for: PrismaticWeb.Contexts.OsintBehavior)
Mox.defmock(PrismaticWeb.Contexts.FraudInvestigationMock, for: PrismaticWeb.Contexts.FraudInvestigationBehavior)
Mox.defmock(PrismaticWeb.Contexts.InvestigationPlatformMock, for: PrismaticWeb.Contexts.InvestigationPlatformBehavior)

# Configure Ecto Sandbox for concurrent test isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)

# Test helper module for database management
defmodule PrismaticWebTest.DatabaseHelpers do
  @moduledoc """
  Helpers for managing test database state and isolation.
  """

  import Ecto.Query

  alias Ecto.Adapters.SQL.Sandbox

  @doc """
  Sets up database sandbox for both repos in a test.

  ## Usage

      setup :setup_database
  """
  def setup_database(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    {:ok, []}
  end

  @doc """
  Sets up database sandbox with async mode for both repos.

  ## Usage

      setup :setup_database_async
  """
  def setup_database_async(_context) do
    :ok = Sandbox.checkout(Prismatic.Repo)
    Sandbox.mode(Prismatic.Repo, {:shared, self()})
    {:ok, []}
  end

  @doc """
  Resets all databases to a clean state.

  Useful for integration tests or cleanup after failed tests.
  """
  def reset_all_databases do
    Prismatic.Repo.delete_all(from(t in "storage_data", select: t), [])
    # Add any prismatic_web specific cleanup here
  end
end
