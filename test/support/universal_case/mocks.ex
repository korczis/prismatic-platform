defmodule Prismatic.UniversalCase.Mocks do
  @moduledoc """
  Centralized mock management for test isolation.
  Provides standardized mocks for all Prismatic subsystems.
  """

  @doc """
  Setup mock for a module with given implementation.
  Returns cleanup function for on_exit.
  """
  def setup_mock(module, mock_impl) do
    # Use Mox for behavior-based mocking when available, fallback to :meck
    case Code.ensure_loaded(Mox) do
      {:module, Mox} ->
        setup_mox_mock(module, mock_impl)
      _ ->
        setup_meck_mock(module, mock_impl)
    end
  end

  defp setup_mox_mock(module, mock_impl) do
    mock_name = :"#{module}Mock"

    # Create mock if it doesn't exist
    unless function_exported?(mock_name, :__info__, 1) do
      Mox.defmock(mock_name, for: module)
    end

    # Setup expectations
    Enum.each(mock_impl, fn {fun, impl} ->
      case impl do
        f when is_function(f) ->
          Mox.stub(mock_name, fun, impl)
        value ->
          Mox.stub(mock_name, fun, fn _ -> value end)
      end
    end)

    fn -> Mox.verify!() end
  end

  defp setup_meck_mock(module, mock_impl) do
    :meck.new(module, [:passthrough])

    Enum.each(mock_impl, fn {fun, impl} ->
      :meck.expect(module, fun, impl)
    end)

    fn -> :meck.unload(module) end
  end

  @doc """
  Create GenServer mock that responds to specified calls.
  """
  def mock_genserver(name, responses \\ %{}) do
    {:ok, pid} = GenServer.start_link(
      Prismatic.UniversalCase.Mocks.GenServerMock,
      responses,
      name: name
    )

    # Register cleanup
    ExUnit.Callbacks.on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1000)
      end
    end)

    pid
  end

  @doc """
  Mock MCP blackboard operations.

  ## Usage

      test "blackboard operations" do
        mock_blackboard(%{
          create: fn _key -> {:ok, %{id: "test_frame"}} end,
          get: fn "test_key" -> {:ok, %{data: %{result: "success"}}} end
        })

        # Use blackboard operations in test
      end
  """
  def mock_blackboard(responses \\ %{}) do
    default_responses = %{
      create: fn _key -> {:ok, %{id: unique_id("frame")}} end,
      get: fn _key -> {:ok, %{data: %{}}} end,
      append: fn _key, _value -> {:ok, %{}} end,
      query: fn _query -> {:ok, []} end,
      delete: fn _key -> :ok end,
      list_keys: fn -> {:ok, []} end
    }

    merged = Map.merge(default_responses, responses)
    mock_genserver(PrismaticBlackboard.Mock, merged)
  end

  @doc """
  Mock mycelium commander for pattern propagation tests.

  ## Usage

      test "pattern propagation" do
        mock_mycelium_commander(
          propagate: fn _scope, _opts ->
            {:ok, %{patterns_propagated: 10, success_rate: 0.95}}
          end
        )

        # Test mycelial operations
      end
  """
  def mock_mycelium_commander(opts \\ []) do
    responses = %{
      propagate: Keyword.get(opts, :propagate, fn _scope, _opts ->
        {:ok, %{
          patterns_discovered: 15,
          patterns_propagated: 12,
          domains_affected: [:osint, :nabla, :catch],
          success_rate: 0.95,
          duration_ms: 250
        }}
      end),

      evolve: Keyword.get(opts, :evolve, fn _gen, _opts ->
        {:ok, %{
          patterns_evolved: 8,
          fitness_improvement: 0.15,
          generation: 2,
          convergence: false
        }}
      end),

      status: Keyword.get(opts, :status, fn ->
        {:ok, %{
          overall_health: 0.95,
          active_signals: 5,
          emergent_patterns: 2,
          network_connectivity: 0.88
        }}
      end),

      analyze_emergence: Keyword.get(opts, :analyze_emergence, fn _opts ->
        {:ok, [
          %{type: :collective_decision_making, confidence: 0.92},
          %{type: :swarm_coordination, confidence: 0.87}
        ]}
      end),

      get_emergent_patterns: Keyword.get(opts, :get_emergent_patterns, fn ->
        {:ok, [
          %{type: :self_organization, confidence: 0.85, participants: 8}
        ]}
      end)
    }

    mock_genserver(Prismatic.Mycelium.CommanderMock, responses)
  end

  @doc """
  Mock agent execution for testing workflows.

  ## Usage

      test "agent coordination" do
        mock_agent_execution([
          {"osint_specialist", {:ok, %{findings: ["domain_info"]}}},
          {"risk_analyst", {:ok, %{risk_level: :medium}}}
        ])

        # Test agent coordination
      end
  """
  def mock_agent_execution(agent_responses) when is_list(agent_responses) do
    responses = Enum.into(agent_responses, %{})

    mock_responses = %{
      execute_task: fn agent_id, _task ->
        Map.get(responses, agent_id, {:error, :agent_not_found})
      end,

      route_task: fn task ->
        # Route to first available agent
        case Map.keys(responses) do
          [] -> {:error, :no_agents_available}
          [agent_id | _] ->
            result = Map.get(responses, agent_id, {:ok, %{}})
            case result do
              {:ok, data} -> {:ok, Map.put(data, :agent_id, agent_id)}
              error -> error
            end
        end
      end,

      list_agents: fn ->
        {:ok, Enum.map(Map.keys(responses), fn agent_id ->
          %{id: agent_id, status: :idle, capabilities: ["test"]}
        end)}
      end,

      health_check: fn agent_id ->
        if Map.has_key?(responses, agent_id) do
          {:ok, %{status: :healthy, last_heartbeat: DateTime.utc_now()}}
        else
          {:error, :not_found}
        end
      end
    }

    mock_genserver(PrismaticAgents.Mock, mock_responses)
  end

  @doc """
  Mock storage operations for testing.
  """
  def mock_storage(storage_responses \\ %{}) do
    default_responses = %{
      put: fn _adapter, _key, _value -> :ok end,
      get: fn _adapter, _key -> {:error, :not_found} end,
      delete: fn _adapter, _key -> :ok end,
      list: fn _adapter -> {:ok, []} end,
      stream: fn _adapter, _query -> [] end
    }

    merged = Map.merge(default_responses, storage_responses)
    mock_genserver(PrismaticStorage.Mock, merged)
  end

  @doc """
  Mock OSINT sources for testing intelligence gathering.
  """
  def mock_osint_sources(source_responses \\ %{}) do
    default_responses = %{
      query: fn _source, _target ->
        {:ok, %{
          found: true,
          data: %{confidence: 0.85},
          source: "mock_osint"
        }}
      end,

      health_check: fn _source -> {:ok, :healthy} end,

      get_capabilities: fn _source ->
        {:ok, ["domain_analysis", "email_intelligence"]}
      end
    }

    merged = Map.merge(default_responses, source_responses)
    mock_genserver(Prismatic.OSINT.SourcesMock, merged)
  end

  @doc """
  Setup comprehensive mocks for integration testing.
  Returns cleanup functions for all mocks.

  ## Usage

      setup do
        cleanup_fns = mock_integration_environment()
        on_exit(fn -> Enum.each(cleanup_fns, & &1.()) end)
        :ok
      end
  """
  def mock_integration_environment(opts \\ []) do
    cleanup_fns = []

    # Mock MCP blackboard
    mock_blackboard()
    cleanup_fns = [fn -> cleanup_genserver(PrismaticBlackboard.Mock) end | cleanup_fns]

    # Mock agents
    mock_agent_execution(Keyword.get(opts, :agents, [
      {"test_agent", {:ok, %{result: "success"}}}
    ]))
    cleanup_fns = [fn -> cleanup_genserver(PrismaticAgents.Mock) end | cleanup_fns]

    # Mock storage if requested
    if Keyword.get(opts, :mock_storage, true) do
      mock_storage()
      cleanup_fns = [fn -> cleanup_genserver(PrismaticStorage.Mock) end | cleanup_fns]
    end

    # Mock mycelium if requested
    if Keyword.get(opts, :mock_mycelium, true) do
      mock_mycelium_commander()
      cleanup_fns = [fn -> cleanup_genserver(Prismatic.Mycelium.CommanderMock) end | cleanup_fns]
    end

    cleanup_fns
  end

  defp cleanup_genserver(name) do
    case Process.whereis(name) do
      nil -> :ok
      pid ->
        if Process.alive?(pid) do
          GenServer.stop(pid, :normal, 1000)
        end
    end
  end

  defp unique_id(prefix \\ "mock") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end
end

defmodule Prismatic.UniversalCase.Mocks.GenServerMock do
  @moduledoc """
  Generic GenServer mock for testing.
  """
  use GenServer

  def init(responses), do: {:ok, responses}

  def handle_call(request, _from, responses) do
    result = case request do
      {fun, args} when is_list(args) ->
        case Map.get(responses, fun) do
          nil -> {:error, :not_mocked}
          impl when is_function(impl) -> apply(impl, args)
          value -> value
        end

      fun when is_atom(fun) ->
        case Map.get(responses, fun) do
          nil -> {:error, :not_mocked}
          impl when is_function(impl, 0) -> impl.()
          impl when is_function(impl) -> impl.()
          value -> value
        end

      _ ->
        {:error, :invalid_request}
    end

    {:reply, result, responses}
  end

  def handle_cast(_request, responses) do
    {:noreply, responses}
  end
end
