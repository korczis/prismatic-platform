defmodule Prismatic.Investigations.OsintCollector do
  @moduledoc """
  OSINT Collection orchestrator for investigation workflows.

  Coordinates multiple OSINT agents based on identifier type, executes them
  in parallel using Task.async_stream, and aggregates results into IRResult
  records for downstream analysis.

  ## Architecture

  The OsintCollector integrates with the RunCoordinator during the `:osint_collection`
  phase of the epistemic investigation pipeline:

  ```
  OrchestrationBridge.execute_investigation/2
      |
      v
  RunCoordinator (osint_collection phase)
      |
      v
  OsintCollector.collect/2
      |
      v
  [Agent 1, Agent 2, Agent 3] (parallel via Task.async_stream)
      |
      v
  IRResult records created
      |
      v
  RunCoordinator.advance_phase(:ir_analysis)
  ```

  ## Agent Selection

  Agents are selected based on identifier type:

  - `:email` - email-intelligence-specialist, osint-engines-specialist
  - `:ico` - czech-business-intelligence-specialist, osint-engines-specialist
  - `:domain` - osint-engines-specialist
  - `:phone` - osint-engines-specialist
  - `:person` - osint-engines-specialist, czech-business-intelligence-specialist

  ## Error Handling

  - Agent timeouts result in fallback stub responses
  - Individual agent failures don't fail the entire collection
  - All operations are logged via Telemetry
  - Progress is broadcast via Phoenix.PubSub

  ## Examples

      # Start OSINT collection for a run
      {:ok, results} = OsintCollector.collect(run_id, %{
        identifier: "test@example.com",
        identifier_type: :email,
        case_id: case_id
      })

      # Get agents for identifier type
      agents = OsintCollector.get_agents_for_type(:email)
      # => ["email-intelligence-specialist", "osint-engines-specialist"]
  """

  require Logger

  alias Phoenix.PubSub
  alias Prismatic.Agents.Executor
  alias Prismatic.Investigations
  alias Prismatic.Investigations.IRResult

  @type run_id :: String.t()
  @type agent_id :: String.t()
  @type identifier_type :: :email | :ico | :phone | :url | :domain | :ip | :person | :organization
  @type collection_result :: {:ok, list(IRResult.t())} | {:error, term()}
  @type agent_result :: {:ok, map()} | {:error, term()}

  # Agent pools by identifier type (string agent IDs for MCP compatibility)
  @osint_agents %{
    email: [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "risk-intelligence-commander"
    ],
    ico: ["czech-business-intelligence-specialist", "osint-engines-specialist"],
    domain: [
      "domain-intelligence-specialist",
      "osint-engines-specialist",
      "google-hacking-specialist"
    ],
    url: ["url-intelligence-specialist", "web-crawler-specialist", "osint-engines-specialist"],
    phone: ["phone-intelligence-specialist", "osint-engines-specialist"],
    ip: ["ip-intelligence-specialist", "osint-engines-specialist"],
    person: ["person-intelligence-specialist", "osint-engines-specialist"],
    organization: ["czech-business-intelligence-specialist", "osint-engines-specialist"],
    address: ["osint-engines-specialist", "google-hacking-specialist"]
  }

  # Configuration
  @agent_timeout_ms 30_000
  @max_concurrent_agents 5
  @pubsub_topic "epistemic_runs"

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Execute OSINT collection for an epistemic run.

  Coordinates multiple OSINT agents based on the identifier type, executes
  them in parallel, and creates IRResult records for each agent's output.

  ## Parameters
    - `run_id` - UUID of the EpistemicRun
    - `params` - Collection parameters:
      - `:identifier` - Target identifier (email, ICO, domain, etc.)
      - `:identifier_type` - Type atom (:email, :ico, :domain, etc.)
      - `:case_id` - UUID of the investigation Case

  ## Returns
    - `{:ok, [IRResult.t()]}` - List of created IRResult records
    - `{:error, term()}` - Error if collection fails entirely

  ## Examples

      iex> OsintCollector.collect("run-uuid", %{
      ...>   identifier: "test@example.com",
      ...>   identifier_type: :email,
      ...>   case_id: "case-uuid"
      ...> })
      {:ok, [%IRResult{}, %IRResult{}]}
  """
  @spec collect(run_id(), map()) :: collection_result()
  def collect(run_id, params) when is_binary(run_id) and is_map(params) do
    identifier = Map.get(params, :identifier)
    identifier_type = Map.get(params, :identifier_type)

    Logger.info("Starting OSINT collection",
      run_id: run_id,
      identifier: identifier,
      identifier_type: identifier_type
    )

    emit_telemetry(:collection_started, %{run_id: run_id, identifier_type: identifier_type})

    # Get agents for this identifier type
    agents = get_agents_for_type(identifier_type)

    Logger.info("Selected #{length(agents)} agents for collection",
      run_id: run_id,
      agents: agents
    )

    # Broadcast collection start
    broadcast_progress(run_id, :collection_started, %{
      agents: agents,
      identifier: identifier
    })

    # Execute agents in parallel with Task.async_stream
    start_time = System.monotonic_time(:millisecond)

    results =
      agents
      |> Task.async_stream(
        fn agent_id ->
          execute_agent_with_fallback(agent_id, identifier, params)
        end,
        max_concurrency: @max_concurrent_agents,
        timeout: @agent_timeout_ms,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> {:error, :timeout}
        {:exit, reason} -> {:error, reason}
      end)
      |> Enum.with_index()
      |> Enum.map(fn {result, index} ->
        agent_id = Enum.at(agents, index)
        {agent_id, result}
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Create IRResult records for successful results
    ir_results = create_ir_results(run_id, results)

    # Emit completion telemetry
    successful_count = Enum.count(ir_results, &match?({:ok, _}, &1))
    failed_count = length(agents) - successful_count

    emit_telemetry(:collection_completed, %{
      run_id: run_id,
      duration_ms: duration_ms,
      successful: successful_count,
      failed: failed_count
    })

    # Broadcast completion
    broadcast_progress(run_id, :collection_completed, %{
      duration_ms: duration_ms,
      results_count: successful_count,
      failed_count: failed_count
    })

    Logger.info("OSINT collection completed",
      run_id: run_id,
      duration_ms: duration_ms,
      successful: successful_count,
      failed: failed_count
    )

    # Extract successful IRResults
    successful_results =
      ir_results
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, result} -> result end)

    {:ok, successful_results}
  rescue
    e in [RuntimeError, ArgumentError, KeyError, ErlangError] ->
      Logger.warning("OSINT collection failed",
        run_id: run_id,
        error: inspect(e)
      )

      emit_telemetry(:collection_failed, %{
        run_id: run_id,
        error: inspect(e)
      })

      {:error, {:collection_failed, e}}
  end

  @doc """
  Get the list of agents for a specific identifier type.

  Returns the agent IDs that should be used for OSINT collection
  based on the target identifier type.

  ## Parameters
    - `identifier_type` - The type of identifier (:email, :ico, :domain, etc.)

  ## Returns
    - List of agent ID strings

  ## Examples

      iex> OsintCollector.get_agents_for_type(:email)
      ["email-intelligence-specialist", "osint-engines-specialist"]

      iex> OsintCollector.get_agents_for_type(:ico)
      ["czech-business-intelligence-specialist", "osint-engines-specialist"]

      iex> OsintCollector.get_agents_for_type(:unknown)
      ["osint-engines-specialist"]
  """
  @spec get_agents_for_type(identifier_type()) :: list(agent_id())
  def get_agents_for_type(identifier_type) when is_atom(identifier_type) do
    Map.get(@osint_agents, identifier_type, ["osint-engines-specialist"])
  end

  def get_agents_for_type(_), do: ["osint-engines-specialist"]

  @doc """
  Check if an agent is available for execution.

  In production, this would query the agent registry or health service.
  For MVP, returns true for known agents.

  ## Parameters
    - `agent_id` - The agent identifier string

  ## Returns
    - `true` if agent is available, `false` otherwise

  ## Examples

      iex> OsintCollector.agent_available?("email-intelligence-specialist")
      true

      iex> OsintCollector.agent_available?("unknown-agent")
      false
  """
  @spec agent_available?(agent_id()) :: boolean()
  def agent_available?(agent_id) when is_binary(agent_id) do
    known_agents = [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "czech-business-intelligence-specialist",
      "google-hacking-specialist",
      "web-crawler-specialist",
      "risk-intelligence-commander",
      "identity-intelligence-commander",
      "pattern-analysis-specialist"
    ]

    agent_id in known_agents
  end

  @doc """
  Get collection statistics for a run.

  Returns aggregate statistics about the OSINT collection phase
  for a specific run.

  ## Parameters
    - `run_id` - UUID of the EpistemicRun

  ## Returns
    - Map with collection statistics

  ## Examples

      iex> OsintCollector.get_collection_stats("run-uuid")
      %{
        total_results: 5,
        by_agent: %{
          "email-intelligence-specialist" => 1,
          "osint-engines-specialist" => 1
        },
        avg_confidence: 0.82
      }
  """
  @spec get_collection_stats(run_id()) :: map()
  def get_collection_stats(run_id) when is_binary(run_id) do
    ir_results = Investigations.list_ir_results(run_id, artifact_type: :osint_data)

    by_agent =
      ir_results
      |> Enum.group_by(& &1.agent_id)
      |> Map.new(fn {agent_id, results} -> {agent_id, length(results)} end)

    avg_confidence =
      case ir_results do
        [] ->
          0.0

        results ->
          results
          |> Enum.map(& &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(results))
          |> Float.round(2)
      end

    %{
      total_results: length(ir_results),
      by_agent: by_agent,
      avg_confidence: avg_confidence
    }
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - Agent Execution
  # ============================================================================

  @spec execute_agent_with_fallback(agent_id(), String.t(), map()) :: agent_result()
  defp execute_agent_with_fallback(agent_id, identifier, params) do
    Logger.debug("Executing agent",
      agent_id: agent_id,
      identifier: identifier
    )

    # Try to execute real agent first
    case execute_agent(agent_id, identifier, params) do
      {:ok, _data} = success ->
        success

      {:error, reason} ->
        Logger.warning("Agent execution failed, using fallback",
          agent_id: agent_id,
          reason: inspect(reason)
        )

        # Fall back to mock agent response
        execute_fallback_agent(agent_id, identifier)
    end
  end

  @spec execute_agent(agent_id(), String.t(), map()) :: agent_result()
  defp execute_agent(agent_id, identifier, _params) do
    # Check if Prismatic.Agents.Executor exists and is available
    # For MVP, we use mock agents directly
    # In production, this would route to the actual agent executor

    if Code.ensure_loaded?(Prismatic.Agents.Executor) and
         function_exported?(Prismatic.Agents.Executor, :execute, 2) do
      try do
        case apply(Prismatic.Agents.Executor, :execute, [agent_id, %{identifier: identifier}]) do
          {:ok, result} -> {:ok, result}
          {:error, _} = error -> error
          result when is_map(result) -> {:ok, result}
          _ -> {:error, :invalid_response}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] -> {:error, e}
      end
    else
      # Use mock agent for MVP
      execute_fallback_agent(agent_id, identifier)
    end
  end

  @spec execute_fallback_agent(agent_id(), String.t()) :: agent_result()
  defp execute_fallback_agent(agent_id, identifier) do
    # Use real OSINT Executor for actual data collection
    Logger.info("Executing real OSINT agent: #{agent_id} for identifier: #{identifier}")

    case Executor.execute(agent_id, %{identifier: identifier}) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} ->
        Logger.warning("Agent #{agent_id} failed: #{inspect(reason)}, returning empty result")
        # Return a minimal valid response on error
        {:ok,
         %{
           agent_id: agent_id,
           artifact_type: :osint_data,
           confidence: 0.0,
           data: %{
             identifier: identifier,
             error: inspect(reason),
             status: "agent_execution_failed"
           },
           source: "osint_collector",
           metadata: %{
             real_data: false,
             error: true,
             generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }}
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - IRResult Creation
  # ============================================================================

  @spec create_ir_results(run_id(), list({agent_id(), agent_result()})) ::
          list({:ok, IRResult.t()} | {:error, term()})
  defp create_ir_results(run_id, agent_results) do
    Enum.map(agent_results, fn {agent_id, result} ->
      case result do
        {:ok, data} ->
          create_ir_result(run_id, agent_id, data)

        {:error, reason} ->
          Logger.warning("Skipping IRResult creation for failed agent",
            agent_id: agent_id,
            reason: inspect(reason)
          )

          {:error, {:agent_failed, agent_id, reason}}
      end
    end)
  end

  # Not `defp`: exposed so a deterministic test can call the actual
  # artifact_hash -> IRResult.artifact_hashes extraction directly with a
  # synthetic agent result, instead of only through a :live_network test
  # or by bypassing this function entirely and inserting IRResult rows
  # with artifact_hashes pre-set (per AI review gate finding, P1/tests --
  # this exact glue code had zero deterministic coverage). `@doc false`
  # since it's still an internal implementation detail, not part of this
  # module's public collection API.
  @doc false
  @spec create_ir_result(run_id(), agent_id(), map()) :: {:ok, IRResult.t()} | {:error, term()}
  def create_ir_result(run_id, agent_id, data) do
    # Extract fields from agent response
    artifact_type = Map.get(data, :artifact_type, :osint_data)
    confidence = Map.get(data, :confidence, 0.5)
    source = Map.get(data, :source, "osint_collector")
    result_data = Map.get(data, :data, data)
    metadata = Map.get(data, :metadata, %{})

    # ADR-028: agents that persisted a raw provenance artifact (e.g.
    # CzechBusiness/ARES) surface its content hash here so the IRResult
    # carries a real custody link back to the raw source response.
    artifact_hashes =
      case Map.get(data, :artifact_hash) do
        hash when is_binary(hash) and hash != "" -> [hash]
        _ -> []
      end

    ir_attrs = %{
      run_id: run_id,
      agent_id: normalize_agent_id(agent_id, data),
      artifact_type: artifact_type,
      confidence: confidence,
      artifact_hashes: artifact_hashes,
      data: result_data,
      source: source,
      metadata:
        Map.merge(metadata, %{
          collected_by: "osint_collector",
          collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
    }

    case Investigations.create_ir_result(ir_attrs) do
      {:ok, ir_result} ->
        Logger.debug("Created IRResult",
          id: ir_result.id,
          agent_id: agent_id
        )

        {:ok, ir_result}

      {:error, changeset} ->
        Logger.error("Failed to create IRResult",
          agent_id: agent_id,
          errors: inspect(changeset.errors)
        )

        {:error, {:ir_result_creation_failed, changeset}}
    end
  end

  @spec normalize_agent_id(agent_id(), map()) :: String.t()
  defp normalize_agent_id(agent_id, data) do
    # Use agent_id from data if present (from MockAgents), otherwise use param
    case Map.get(data, :agent_id) do
      nil -> agent_id
      id when is_binary(id) -> id
      id when is_atom(id) -> Atom.to_string(id)
      _ -> agent_id
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - PubSub & Telemetry
  # ============================================================================

  @spec broadcast_progress(run_id(), atom(), map()) :: :ok
  defp broadcast_progress(run_id, event, data) do
    message = %{
      run_id: run_id,
      event: event,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    PubSub.broadcast(
      PrismaticWeb.PubSub,
      "#{@pubsub_topic}:#{run_id}",
      {:osint_collection, message}
    )

    :ok
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("Failed to broadcast progress",
        run_id: run_id,
        event: event,
        error: inspect(e)
      )

      :ok
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :investigations, :osint_collector, event],
      %{timestamp: System.system_time(:millisecond)},
      metadata
    )

    :ok
  rescue
    _e in [RuntimeError, ArgumentError] -> :ok
  end
end
