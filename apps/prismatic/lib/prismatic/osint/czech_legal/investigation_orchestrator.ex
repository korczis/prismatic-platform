defmodule Prismatic.OSINT.CzechLegal.InvestigationOrchestrator do
  @moduledoc """
  Orchestrates Czech Legal OSINT investigations across multiple data sources.

  This GenServer coordinates the execution of distributed OSINT agents (Executors, CourtCases),
  aggregates results through AggregatorAgent, persists findings to the database, and provides
  real-time progress updates via Phoenix PubSub.

  ## State Machine

  Investigation lifecycle states:

      :queued          # Investigation created, not started
        ↓
      :initializing    # Loading config, validating entity
        ↓
      :in_progress     # Executing agents (Executors, CourtCases)
        ↓ (all agents complete)
      :aggregating     # AggregatorAgent normalizing results
        ↓
      :persisting      # Saving to database
        ↓
      :completed       # Investigation finished successfully

      # Error path at any stage → :failed

  ## Progress Calculation

  Weighted progress based on agent complexity:
  - ExecutorsAgent: 30% of total progress
  - CourtCasesAgent: 40% of total progress (HTML parsing is slow)
  - AggregatorAgent: 20% of total progress
  - Persistence: 10% of total progress

  ## Phoenix PubSub Events

  Broadcasts to channel `"investigation:{investigation_id}"`:

  ### Progress Event
      %{
        type: :progress,
        investigation_id: String.t(),
        state: atom(),
        progress_percentage: integer(),
        current_agent: atom() | nil,
        completed_agents: [atom()],
        message: String.t()
      }

  ### State Transition Event
      %{
        type: :state_change,
        investigation_id: String.t(),
        from_state: atom(),
        to_state: atom(),
        timestamp: DateTime.t()
      }

  ### Completion Event
      %{
        type: :completed,
        investigation_id: String.t(),
        results: map(),
        duration_ms: integer()
      }

  ### Error Event
      %{
        type: :error,
        investigation_id: String.t(),
        error: String.t(),
        partial_results: boolean()
      }

  ## Examples

      # Start a new investigation
      {:ok, investigation_id} = InvestigationOrchestrator.start_investigation(
        "12345678",  # ICO
        %{entity_type: :company, entity_name: "Example s.r.o."}
      )

      # Check progress
      {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)
      # => %{state: :in_progress, progress_percentage: 45, ...}

      # Get full investigation details
      {:ok, investigation} = InvestigationOrchestrator.get_investigation(investigation_id)

      # Cancel running investigation
      :ok = InvestigationOrchestrator.cancel_investigation(investigation_id)

  ## Database Schema

  Uses `Prismatic.OSINT.Investigation` as the main record with associations to:
  - `Prismatic.OSINT.CzechLegal.EnforcementProceeding`
  - `Prismatic.OSINT.CzechLegal.CourtCase`
  - `Prismatic.OSINT.CzechLegal.ISIRProceeding`
  - `Prismatic.OSINT.CzechLegal.CommercialRegisterResult`

  ## Telemetry Events

  Emits comprehensive telemetry at every lifecycle phase:

      [:prismatic_osint, :investigation, :started]
      [:prismatic_osint, :investigation, :state_change]
      [:prismatic_osint, :investigation, :agent_started]
      [:prismatic_osint, :investigation, :agent_completed]
      [:prismatic_osint, :investigation, :completed]
      [:prismatic_osint, :investigation, :failed]
  """

  use GenServer
  require Logger

  alias Prismatic.Repo
  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.CzechLegal.Agents.{ExecutorsAgent, CourtCasesAgent, AggregatorAgent}
  alias Prismatic.OSINT.CzechLegal.{EnforcementProceeding, CourtCase}

  # 2 minutes for investigation
  @timeout 120_000
  # 1 minute per agent
  @agent_timeout 60_000

  # Client API

  @doc """
  Start the InvestigationOrchestrator GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Start a new investigation for the given entity.

  ## Parameters

  - `entity_id` - Entity identifier (ICO for companies, name for individuals)
  - `opts` - Investigation options:
    - `:entity_type` - `:company` or `:individual` (required)
    - `:entity_name` - Display name for the entity (optional)
    - `:metadata` - Additional metadata (optional)

  ## Returns

  - `{:ok, investigation_id}` - Investigation started successfully
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> InvestigationOrchestrator.start_investigation(
      ...>   "12345678",
      ...>   %{entity_type: :company, entity_name: "Example s.r.o."}
      ...> )
      {:ok, "inv-abc123"}
  """
  @spec start_investigation(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def start_investigation(entity_id, opts \\ %{}) do
    GenServer.call(__MODULE__, {:start_investigation, entity_id, opts}, @timeout)
  end

  @doc """
  Get investigation details including current state and results.

  ## Parameters

  - `investigation_id` - Unique investigation identifier

  ## Returns

  - `{:ok, investigation_data}` - Investigation found
  - `{:error, :not_found}` - Investigation does not exist

  ## Examples

      iex> InvestigationOrchestrator.get_investigation("inv-abc123")
      {:ok, %{
        id: "inv-abc123",
        state: :completed,
        entity_id: "12345678",
        results: %{...},
        ...
      }}
  """
  @spec get_investigation(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_investigation(investigation_id) do
    GenServer.call(__MODULE__, {:get_investigation, investigation_id}, 5_000)
  end

  @doc """
  Get current progress for an investigation.

  ## Parameters

  - `investigation_id` - Unique investigation identifier

  ## Returns

  - `{:ok, progress_data}` - Progress information
  - `{:error, :not_found}` - Investigation does not exist

  ## Examples

      iex> InvestigationOrchestrator.get_progress("inv-abc123")
      {:ok, %{
        state: :in_progress,
        progress_percentage: 45,
        current_agent: :court_cases,
        completed_agents: [:executors]
      }}
  """
  @spec get_progress(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_progress(investigation_id) do
    GenServer.call(__MODULE__, {:get_progress, investigation_id}, 5_000)
  end

  @doc """
  Cancel a running investigation.

  This will attempt to gracefully stop all running agents and mark the investigation as cancelled.

  ## Parameters

  - `investigation_id` - Unique investigation identifier

  ## Returns

  - `:ok` - Investigation cancelled successfully
  - `{:error, reason}` - Failed to cancel investigation

  ## Examples

      iex> InvestigationOrchestrator.cancel_investigation("inv-abc123")
      :ok
  """
  @spec cancel_investigation(String.t()) :: :ok | {:error, term()}
  def cancel_investigation(investigation_id) do
    GenServer.call(__MODULE__, {:cancel_investigation, investigation_id}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("InvestigationOrchestrator started")

    :telemetry.execute(
      [:prismatic_osint, :orchestrator, :started],
      %{system_time: System.system_time()},
      %{module: __MODULE__}
    )

    {:ok,
     %{
       # investigation_id => investigation_state
       investigations: %{},
       # investigation_id => Task ref
       running_tasks: %{},
       # investigation_id => current sequence number
       event_sequence: %{}
     }}
  end

  @impl true
  def handle_call({:start_investigation, entity_id, opts}, _from, state) do
    # Fix #5: Check for existing in-progress investigation to prevent duplicates
    case Repo.get_by(Investigation, entity_id: entity_id, status: "running") do
      nil ->
        # No existing investigation, proceed
        investigation_id = generate_investigation_id()

        Logger.info("Starting investigation #{investigation_id} for entity: #{entity_id}")

        # Create investigation record in database
        case create_investigation_record(investigation_id, entity_id, opts) do
          {:ok, investigation} ->
            # Initialize investigation state
            investigation_state = %{
              investigation_id: investigation_id,
              entity_id: entity_id,
              entity_type: opts[:entity_type] || :company,
              state: :queued,
              progress: 0,
              completed_agents: [],
              current_agent: nil,
              started_at: DateTime.utc_now(),
              sequence_number: 0,
              db_investigation: investigation
            }

            # Start investigation asynchronously
            task =
              Task.async(fn ->
                run_investigation(investigation_state)
              end)

            new_state = %{
              state
              | investigations:
                  Map.put(state.investigations, investigation_id, investigation_state),
                running_tasks: Map.put(state.running_tasks, investigation_id, task.ref)
            }

            # Broadcast initial state
            broadcast_progress(investigation_id, investigation_state, "Investigation queued")

            # Emit telemetry
            :telemetry.execute(
              [:prismatic_osint, :investigation, :started],
              %{system_time: System.system_time()},
              %{investigation_id: investigation_id, entity_id: entity_id}
            )

            {:reply, {:ok, investigation_id}, new_state}

          {:error, reason} ->
            Logger.error("Failed to create investigation record: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      existing ->
        # Investigation already in progress for this entity
        Logger.warning(
          "Investigation already in progress for entity #{entity_id}: #{existing.investigation_id}"
        )

        {:reply, {:error, :investigation_in_progress, existing.investigation_id}, state}
    end
  end

  @impl true
  def handle_call({:get_investigation, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        # Try loading from database
        case load_investigation_from_db(investigation_id) do
          {:ok, investigation} ->
            {:reply, {:ok, investigation}, state}

          {:error, :not_found} ->
            {:reply, {:error, :not_found}, state}
        end

      investigation_state ->
        {:reply, {:ok, format_investigation_response(investigation_state)}, state}
    end
  end

  @impl true
  def handle_call({:get_progress, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      investigation_state ->
        progress = %{
          state: investigation_state.state,
          progress_percentage: investigation_state.progress,
          current_agent: investigation_state.current_agent,
          completed_agents: investigation_state.completed_agents
        }

        {:reply, {:ok, progress}, state}
    end
  end

  @impl true
  def handle_call({:cancel_investigation, investigation_id}, _from, state) do
    case Map.get(state.running_tasks, investigation_id) do
      nil ->
        {:reply, {:error, :not_running}, state}

      task_ref ->
        # Kill the task
        Task.shutdown(task_ref, :brutal_kill)

        # Update investigation state
        case Map.get(state.investigations, investigation_id) do
          nil ->
            {:reply, {:ok}, state}

          investigation_state ->
            updated_state = %{investigation_state | state: :cancelled}

            # Update database
            update_investigation_status(investigation_state.db_investigation, :cancelled, nil)

            # Broadcast cancellation
            broadcast_state_change(investigation_id, investigation_state.state, :cancelled)

            new_state = %{
              state
              | investigations: Map.put(state.investigations, investigation_id, updated_state),
                running_tasks: Map.delete(state.running_tasks, investigation_id)
            }

            {:reply, :ok, new_state}
        end
    end
  end

  @impl true
  def handle_info({ref, {:investigation_completed, investigation_id, result}}, state) do
    # Task completed successfully
    Process.demonitor(ref, [:flush])

    investigation_state = Map.get(state.investigations, investigation_id)

    if investigation_state do
      updated_state = %{investigation_state | state: :completed, progress: 100}

      new_state = %{
        state
        | investigations: Map.put(state.investigations, investigation_id, updated_state),
          running_tasks: Map.delete(state.running_tasks, investigation_id)
      }

      # Broadcast completion
      broadcast_completion(investigation_id, result)

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({ref, {:investigation_failed, investigation_id, error}}, state) do
    # Task failed
    Process.demonitor(ref, [:flush])

    investigation_state = Map.get(state.investigations, investigation_id)

    if investigation_state do
      updated_state = %{investigation_state | state: :failed}

      new_state = %{
        state
        | investigations: Map.put(state.investigations, investigation_id, updated_state),
          running_tasks: Map.delete(state.running_tasks, investigation_id)
      }

      # Broadcast error
      broadcast_error(investigation_id, error, false)

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Task crashed, handled by other clauses
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.warning("InvestigationOrchestrator terminating: #{inspect(reason)}")

    # Cleanup all in-progress investigations
    Enum.each(state.investigations, fn {investigation_id, investigation_state} ->
      if investigation_state.state in [:initializing, :in_progress, :aggregating, :persisting] do
        Logger.error("Investigation #{investigation_id} orphaned due to process termination")

        # Broadcast failure event
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "investigation:#{investigation_id}",
          {:investigation_failed,
           %{
             sequence: investigation_state.sequence_number + 1,
             investigation_id: investigation_id,
             reason: :process_terminated,
             details: inspect(reason)
           }}
        )

        # Update database
        try do
          investigation_state.db_investigation
          |> Investigation.status_changeset(%{
            status: "failed",
            error_message: "Process terminated: #{inspect(reason)}",
            completed_at: DateTime.utc_now()
          })
          |> Repo.update()
        rescue
          e ->
            Logger.error(
              "Failed to update investigation #{investigation_id} on termination: #{inspect(e)}"
            )
        end
      end
    end)

    :ok
  end

  # Private Functions

  defp run_investigation(investigation_state) do
    investigation_id = investigation_state.investigation_id
    entity_id = investigation_state.entity_id
    entity_type = investigation_state.entity_type

    try do
      # Transition to initializing
      transition_state(investigation_state, :initializing, 0, "Initializing investigation...")

      # Transition to in_progress
      transition_state(investigation_state, :in_progress, 5, "Starting data collection...")

      # Execute agents in parallel
      agent_results = execute_agents(investigation_id, entity_id, entity_type)

      # Check if we got any results
      case agent_results do
        {:ok, results} when map_size(results) > 0 ->
          # Transition to aggregating
          transition_state(investigation_state, :aggregating, 70, "Aggregating results...")

          # Aggregate results
          aggregated = aggregate_results(investigation_id, results)

          # Transition to persisting
          transition_state(investigation_state, :persisting, 90, "Saving to database...")

          # Persist to database
          persist_results(investigation_state.db_investigation, aggregated)

          # Calculate duration
          duration_ms =
            DateTime.diff(DateTime.utc_now(), investigation_state.started_at, :millisecond)

          # Mark as completed
          update_investigation_status(
            investigation_state.db_investigation,
            :completed,
            aggregated
          )

          {:investigation_completed, investigation_id,
           %{
             results: aggregated,
             risk_score: aggregated.risk_assessment,
             sources_completed: Map.keys(results),
             total_duration_ms: duration_ms,
             completed_at: DateTime.utc_now()
           }}

        {:partial, results, failed_agents} ->
          # Some agents failed but we have partial results
          Logger.warning(
            "Investigation #{investigation_id} completed with partial results. Failed agents: #{inspect(failed_agents)}"
          )

          transition_state(
            investigation_state,
            :aggregating,
            70,
            "Aggregating partial results..."
          )

          aggregated = aggregate_results(investigation_id, results)

          transition_state(investigation_state, :persisting, 90, "Saving partial results...")

          persist_results(investigation_state.db_investigation, aggregated)

          update_investigation_status(
            investigation_state.db_investigation,
            :completed,
            aggregated
          )

          {:investigation_completed, investigation_id,
           %{
             results: aggregated,
             risk_score: aggregated.risk_assessment,
             sources_completed: Map.keys(results),
             partial: true,
             failed_agents: failed_agents,
             completed_at: DateTime.utc_now()
           }}

        {:error, :all_failed} ->
          Logger.error("Investigation #{investigation_id} failed: all data sources unavailable")

          update_investigation_status(
            investigation_state.db_investigation,
            :failed,
            "All data sources unavailable"
          )

          {:investigation_failed, investigation_id, "All data sources unavailable"}
      end
    rescue
      e ->
        Logger.error("Investigation #{investigation_id} crashed: #{inspect(e)}")

        update_investigation_status(
          investigation_state.db_investigation,
          :failed,
          Exception.message(e)
        )

        {:investigation_failed, investigation_id, Exception.message(e)}
    end
  end

  defp execute_agents(investigation_id, entity_id, entity_type) do
    agents = [
      {:executors, ExecutorsAgent,
       %{investigation_id: investigation_id, entity_id: entity_id, entity_type: entity_type}},
      {:court_cases, CourtCasesAgent,
       %{investigation_id: investigation_id, entity_id: entity_id, entity_type: entity_type}}
    ]

    # Execute agents in parallel with timeout
    results =
      agents
      |> Task.async_stream(
        fn {agent_key, agent_module, task_params} ->
          Logger.info("Starting agent: #{agent_key} for investigation: #{investigation_id}")

          # Broadcast agent started event
          Phoenix.PubSub.broadcast(
            PrismaticWeb.PubSub,
            "investigation:#{investigation_id}",
            {:agent_started, %{agent: agent_key, investigation_id: investigation_id}}
          )

          :telemetry.execute(
            [:prismatic_osint, :investigation, :agent_started],
            %{system_time: System.system_time()},
            %{investigation_id: investigation_id, agent: agent_key}
          )

          result = agent_module.execute_task(task_params)

          # Broadcast agent completed/failed event
          case result do
            {:ok, data} ->
              Phoenix.PubSub.broadcast(
                PrismaticWeb.PubSub,
                "investigation:#{investigation_id}",
                {:agent_completed,
                 %{agent: agent_key, investigation_id: investigation_id, results: data}}
              )

            {:error, reason} ->
              Phoenix.PubSub.broadcast(
                PrismaticWeb.PubSub,
                "investigation:#{investigation_id}",
                {:agent_failed,
                 %{agent: agent_key, investigation_id: investigation_id, error: reason}}
              )
          end

          :telemetry.execute(
            [:prismatic_osint, :investigation, :agent_completed],
            %{system_time: System.system_time()},
            %{
              investigation_id: investigation_id,
              agent: agent_key,
              success: elem(result, 0) == :ok
            }
          )

          {agent_key, result}
        end,
        timeout: @agent_timeout,
        max_concurrency: 2,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    # Separate successful and failed agents
    {successful, failed} =
      Enum.reduce(results, {%{}, []}, fn
        {:ok, {agent_key, {:ok, data}}}, {success, fails} ->
          {Map.put(success, agent_key, data), fails}

        {:ok, {agent_key, {:error, _reason}}}, {success, fails} ->
          {success, [agent_key | fails]}

        {:exit, _reason}, {success, fails} ->
          {success, [:timeout | fails]}
      end)

    cond do
      map_size(successful) == length(agents) ->
        # All agents succeeded
        {:ok, successful}

      map_size(successful) > 0 ->
        # Partial success
        {:partial, successful, failed}

      true ->
        # All failed
        {:error, :all_failed}
    end
  end

  defp aggregate_results(investigation_id, agent_results) do
    # Convert agent results to format expected by AggregatorAgent
    source_results =
      Enum.map(agent_results, fn
        {:executors, data} -> {:executors, data.data}
        {:court_cases, data} -> {:court_cases, data.data}
        {source, data} -> {source, data}
      end)

    case AggregatorAgent.aggregate_results(investigation_id, source_results) do
      {:ok, aggregated} ->
        aggregated

      {:error, reason} ->
        Logger.error("Aggregation failed: #{inspect(reason)}")
        # Return minimal aggregated structure
        %{
          investigation_id: investigation_id,
          risk_assessment: %{overall_score: 0, insolvency_risk: :unknown},
          sources_checked: Map.keys(agent_results),
          aggregated_at: DateTime.utc_now()
        }
    end
  end

  defp persist_results(_investigation, aggregated) do
    # Extract data for persistence
    enforcement_data = extract_enforcement_data(aggregated)
    court_case_data = extract_court_case_data(aggregated)

    # Use Ecto.Multi for transactional insert
    Ecto.Multi.new()
    |> Ecto.Multi.insert_all(:enforcements, EnforcementProceeding, enforcement_data,
      returning: false,
      on_conflict: :nothing
    )
    |> Ecto.Multi.insert_all(:court_cases, CourtCase, court_case_data,
      returning: false,
      on_conflict: :nothing
    )
    |> Repo.transaction()
  end

  defp extract_enforcement_data(aggregated) do
    case get_in(aggregated, [:executors, :proceedings]) do
      nil ->
        []

      proceedings when is_list(proceedings) ->
        Enum.map(proceedings, fn proc ->
          %{
            investigation_id: aggregated.investigation_id,
            file_number: proc[:file_number],
            executor_office: proc[:executor_office],
            debtor_name: proc[:debtor_name],
            amount_owed: proc[:amount_owed],
            status: proc[:status],
            retrieved_at: DateTime.utc_now(),
            inserted_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          }
        end)
    end
  end

  defp extract_court_case_data(aggregated) do
    case get_in(aggregated, [:court_cases, :civil]) do
      nil ->
        []

      cases when is_list(cases) ->
        Enum.map(cases, fn case_data ->
          %{
            investigation_id: aggregated.investigation_id,
            case_number: case_data[:case_number],
            court_name: case_data[:court_name],
            case_type: "civil",
            parties: case_data[:parties],
            status: case_data[:status],
            filed_date: case_data[:filed_date],
            retrieved_at: DateTime.utc_now(),
            inserted_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          }
        end)
    end
  end

  defp create_investigation_record(investigation_id, entity_id, opts) do
    attrs = %{
      investigation_id: investigation_id,
      target_name: opts[:entity_name] || entity_id,
      target_location: opts[:location],
      investigation_type: "czech_legal",
      status: "pending",
      started_at: DateTime.utc_now(),
      metadata: opts[:metadata] || %{}
    }

    Investigation.create_changeset(attrs)
    |> Repo.insert()
  end

  defp update_investigation_status(investigation, status, results) when is_atom(status) do
    update_investigation_status(investigation, Atom.to_string(status), results)
  end

  defp update_investigation_status(investigation, status, results) do
    changeset =
      Investigation.status_changeset(investigation, %{
        status: status,
        completed_at:
          if(status in ["completed", "failed", "cancelled"], do: DateTime.utc_now(), else: nil),
        error_message: if(status == "failed" and is_binary(results), do: results, else: nil),
        metadata:
          if(is_map(results),
            do: Map.put(investigation.metadata || %{}, :results, results),
            else: investigation.metadata
          )
      })

    Repo.update(changeset)
  end

  defp load_investigation_from_db(investigation_id) do
    case Repo.get_by(Investigation, investigation_id: investigation_id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, format_db_investigation(investigation)}
    end
  end

  defp format_investigation_response(investigation_state) do
    %{
      id: investigation_state.investigation_id,
      entity_id: investigation_state.entity_id,
      state: investigation_state.state,
      progress: investigation_state.progress,
      completed_agents: investigation_state.completed_agents,
      started_at: investigation_state.started_at
    }
  end

  defp format_db_investigation(investigation) do
    %{
      id: investigation.investigation_id,
      target_name: investigation.target_name,
      status: investigation.status,
      started_at: investigation.started_at,
      completed_at: investigation.completed_at,
      metadata: investigation.metadata
    }
  end

  defp transition_state(investigation_state, new_state, progress, message) do
    investigation_id = investigation_state.investigation_id
    old_state = investigation_state.state

    Logger.info("Investigation #{investigation_id}: #{old_state} -> #{new_state} (#{progress}%)")

    # Broadcast state change
    broadcast_state_change(investigation_id, old_state, new_state)

    # Broadcast progress with incremented sequence number
    updated_state = %{
      investigation_state
      | state: new_state,
        progress: progress,
        sequence_number: investigation_state.sequence_number + 1
    }

    broadcast_progress(investigation_id, updated_state, message)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_osint, :investigation, :state_change],
      %{system_time: System.system_time(), progress: progress},
      %{investigation_id: investigation_id, from: old_state, to: new_state}
    )
  end

  defp broadcast_progress(investigation_id, investigation_state, message) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "investigation:#{investigation_id}",
      {:progress,
       %{
         sequence: investigation_state.sequence_number,
         investigation_id: investigation_id,
         state: investigation_state.state,
         progress_percentage: investigation_state.progress,
         current_agent: investigation_state.current_agent,
         completed_agents: investigation_state.completed_agents,
         message: message
       }}
    )
  end

  defp broadcast_state_change(investigation_id, from_state, to_state) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "investigation:#{investigation_id}",
      %{
        type: :state_change,
        investigation_id: investigation_id,
        from_state: from_state,
        to_state: to_state,
        timestamp: DateTime.utc_now()
      }
    )
  end

  defp broadcast_completion(investigation_id, results) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "investigation:#{investigation_id}",
      {:investigation_completed,
       %{
         investigation_id: investigation_id,
         results: results.results,
         risk_score: results.risk_score,
         completed_at: results.completed_at
       }}
    )

    :telemetry.execute(
      [:prismatic_osint, :investigation, :completed],
      %{
        duration: results.total_duration_ms || 0,
        agent_count: length(results.sources_completed || [])
      },
      %{investigation_id: investigation_id}
    )
  end

  defp broadcast_error(investigation_id, error, partial_results) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "investigation:#{investigation_id}",
      %{
        type: :error,
        investigation_id: investigation_id,
        error: error,
        partial_results: partial_results
      }
    )

    :telemetry.execute(
      [:prismatic_osint, :investigation, :failed],
      %{system_time: System.system_time()},
      %{investigation_id: investigation_id, error: error}
    )
  end

  defp generate_investigation_id do
    "inv-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
