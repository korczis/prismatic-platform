defmodule PrismaticWeb.Test.AgentRegistryMock do
  @moduledoc """
  Mock implementation of AgentRegistry for testing.

  This module uses Mox to provide a testable implementation of the
  AgentRegistry context, allowing tests to stub responses without
  relying on actual file system operations or real agent data.

  ## Usage

  Configure in test.exs:

      config :prismatic_web, :agent_registry, PrismaticWeb.Test.AgentRegistryMock

  Then in tests, use Mox to stub responses:

      import Mox

      setup :verify_on_exit!

      test "lists agents", %{conn: conn} do
        expect(PrismaticWeb.Test.AgentRegistryMock, :list_agents, fn ->
          [%AgentRegistry.Agent{id: "test", name: "Test Agent"}]
        end)

        {:ok, view, _html} = live(conn, "/agents")
        assert render(view) =~ "Test Agent"
      end
  """

  @behaviour PrismaticWeb.Test.AgentRegistryBehavior

  # Delegate all calls to Mox for stubbing in tests
  defdelegate list_agents(), to: __MODULE__.Impl
  defdelegate get_agent(agent_id), to: __MODULE__.Impl
  defdelegate get_agent_stats(), to: __MODULE__.Impl
  defdelegate search_agents(query), to: __MODULE__.Impl
  defdelegate get_agents_by_classification(classification), to: __MODULE__.Impl
  defdelegate get_agents_by_tier(tier), to: __MODULE__.Impl

  defmodule Impl do
    @moduledoc false

    # Default implementations that return empty/nil values
    # These can be overridden in tests using Mox.expect/3

    def list_agents do
      []
    end

    def get_agent(_agent_id) do
      nil
    end

    def get_agent_stats do
      %{
        total: 0,
        by_classification: %{},
        by_status: %{},
        by_tier: %{}
      }
    end

    def search_agents(_query) do
      []
    end

    def get_agents_by_classification(_classification) do
      []
    end

    def get_agents_by_tier(_tier) do
      []
    end
  end
end
