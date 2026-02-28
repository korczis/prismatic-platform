defmodule PrismaticDd.Session do
  @moduledoc """
  GenServer managing a single DD investigation session.

  Each session represents one investigation lifecycle:
  1. Created with a resolved target
  2. Sources selected and investigation launched
  3. Findings stream in real-time via PubSub
  4. Session completes, findings persisted to database
  5. Entity and case created/updated in DD system

  ## State Machine

      :created --> :running --> :completed
                       |
                       +--> :failed

  ## PubSub Topics

  Sessions broadcast to `"dd:session:{session_id}"` with events:
  - `{:session_started, session_id}`
  - `{:source_started, source_module}`
  - `{:source_completed, source_module, findings_count}`
  - `{:source_failed, source_module, reason}`
  - `{:finding, finding}`
  - `{:session_completed, summary}`
  - `{:session_failed, reason}`

  ## Usage

      # Start a session
      {:ok, pid} = Session.start_link(target: resolved_target, sources: source_modules)

      # Subscribe to updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:session:\#{session_id}")

      # Launch investigation
      Session.run(pid)

      # Get current state
      Session.get_state(pid)
  """

  use GenServer

  require Logger

  alias PrismaticDd.Investigation
  alias PrismaticDd.TargetResolver

  @type session_status :: :created | :running | :completed | :failed

  @type session_state :: %{
          id: String.t(),
          status: session_status(),
          target: TargetResolver.resolved_target(),
          sources: [module()],
          entity_id: String.t() | nil,
          case_id: String.t() | nil,
          create_case: boolean(),
          case_name: String.t() | nil,
          findings: [map()],
          source_progress: %{module() => :pending | :running | :done | {:error, term()}},
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          created_at: DateTime.t(),
          error: term() | nil
        }

  # -- Client API --

  @doc """
  Starts a new investigation session.

  ## Options

  - `:target` (required) - Resolved target from TargetResolver
  - `:sources` - List of source modules (auto-detected if omitted)
  - `:case_id` - Existing case to attach findings to
  - `:create_case` - Automatically create a case after investigation (default: false)
  - `:case_name` - Name for auto-created case (optional, auto-generated if nil)
  - `:name` - GenServer name (defaults to via-tuple with session ID)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    target = Keyword.fetch!(opts, :target)
    session_id = Keyword.get(opts, :id, generate_session_id())
    name = Keyword.get(opts, :name, via_tuple(session_id))

    GenServer.start_link(__MODULE__, {session_id, target, opts}, name: name)
  end

  @doc """
  Starts the investigation. Sources begin querying in parallel.
  """
  @spec run(GenServer.server()) :: :ok | {:error, term()}
  def run(server) do
    GenServer.call(server, :run)
  end

  @doc """
  Returns the current session state.
  """
  @spec get_state(GenServer.server()) :: session_state()
  def get_state(server) do
    GenServer.call(server, :get_state)
  end

  @doc """
  Returns the session ID from a running session.
  """
  @spec session_id(GenServer.server()) :: String.t()
  def session_id(server) do
    GenServer.call(server, :session_id)
  end

  @doc """
  Returns the PubSub topic for a session.
  """
  @spec topic(String.t()) :: String.t()
  def topic(session_id), do: "dd:session:#{session_id}"

  @doc """
  Looks up a session by ID via the Registry.
  """
  @spec lookup(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def lookup(session_id) do
    case Registry.lookup(PrismaticDd.SessionRegistry, session_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Returns the via-tuple for Registry-based naming.
  """
  @spec via_tuple(String.t()) :: {:via, Registry, {module(), String.t()}}
  def via_tuple(session_id) do
    {:via, Registry, {PrismaticDd.SessionRegistry, session_id}}
  end

  # -- GenServer Callbacks --

  @impl true
  def init({session_id, target, opts}) do
    sources =
      Keyword.get_lazy(opts, :sources, fn ->
        PrismaticDd.SourceRegistry.source_modules_for(target.type)
      end)

    source_progress =
      sources
      |> Enum.map(fn mod -> {mod, :pending} end)
      |> Enum.into(%{})

    state = %{
      id: session_id,
      status: :created,
      target: target,
      sources: sources,
      entity_id: Keyword.get(opts, :entity_id),
      case_id: Keyword.get(opts, :case_id),
      create_case: Keyword.get(opts, :create_case, false),
      case_name: Keyword.get(opts, :case_name),
      findings: [],
      source_progress: source_progress,
      started_at: nil,
      completed_at: nil,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      error: nil
    }

    Logger.info("[DD.Session] Created session #{session_id} for #{target.display_name} (#{target.type})")

    {:ok, state}
  end

  @impl true
  def handle_call(:run, _from, %{status: :running} = state) do
    {:reply, {:error, :already_running}, state}
  end

  @impl true
  def handle_call(:run, _from, %{status: :completed} = state) do
    {:reply, {:error, :already_completed}, state}
  end

  @impl true
  def handle_call(:run, _from, state) do
    state = %{state | status: :running, started_at: DateTime.utc_now() |> DateTime.truncate(:second)}

    broadcast(state.id, {:session_started, state.id})

    # Ensure entity exists in DD system
    state = ensure_entity(state)

    # Launch async source queries
    session_pid = self()

    Enum.each(state.sources, fn source_module ->
      Task.start(fn ->
        send(session_pid, {:source_started, source_module})

        result =
          if state.entity_id do
            Investigation.run_for_entity(state.entity_id, [source_module])
          else
            {:error, :no_entity}
          end

        send(session_pid, {:source_result, source_module, result})
      end)
    end)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:session_id, _from, state) do
    {:reply, state.id, state}
  end

  @impl true
  def handle_info({:source_started, source_module}, state) do
    source_progress = Map.put(state.source_progress, source_module, :running)
    state = %{state | source_progress: source_progress}

    broadcast(state.id, {:source_started, source_module})

    {:noreply, state}
  end

  @impl true
  def handle_info({:source_result, source_module, {:ok, result}}, state) do
    findings = result.findings
    source_progress = Map.put(state.source_progress, source_module, :done)

    # Broadcast each finding individually for real-time streaming
    Enum.each(findings, fn finding ->
      broadcast(state.id, {:finding, finding})
    end)

    broadcast(state.id, {:source_completed, source_module, length(findings)})

    state = %{
      state
      | source_progress: source_progress,
        findings: state.findings ++ findings
    }

    state = maybe_complete(state)

    {:noreply, state}
  end

  @impl true
  def handle_info({:source_result, source_module, {:error, reason}}, state) do
    source_progress = Map.put(state.source_progress, source_module, {:error, reason})

    broadcast(state.id, {:source_failed, source_module, reason})

    state = %{state | source_progress: source_progress}
    state = maybe_complete(state)

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[DD.Session] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # -- Private --

  @spec ensure_entity(session_state()) :: session_state()
  defp ensure_entity(%{entity_id: entity_id} = state) when is_binary(entity_id) do
    # Entity already exists, verify it
    case PrismaticDd.get_entity(entity_id) do
      {:ok, _entity} -> state
      {:error, :not_found} -> create_entity(state)
    end
  end

  defp ensure_entity(state), do: create_entity(state)

  @spec create_entity(session_state()) :: session_state()
  defp create_entity(state) do
    target = state.target
    entity_type = TargetResolver.entity_type_for(target.type)

    attrs = %{
      identifiers: target.identifiers,
      metadata: %{
        "investigation_session" => state.id,
        "original_query" => target.query
      }
    }

    case PrismaticDd.create_entity(entity_type, target.display_name, attrs) do
      {:ok, entity} ->
        Logger.info("[DD.Session] Created entity #{entity.id} for session #{state.id}")

        # If there's a case, attach the entity to it
        if state.case_id do
          PrismaticDd.add_entity_to_case(state.case_id, entity.id)
        end

        %{state | entity_id: entity.id}

      {:error, reason} ->
        Logger.error("[DD.Session] Failed to create entity: #{inspect(reason)}")
        state
    end
  end

  @spec create_case_for_session(session_state()) :: session_state()
  defp create_case_for_session(state) do
    case_name =
      state.case_name ||
        "Investigation: #{state.target.display_name}"

    description = """
    Automated investigation for #{state.target.display_name} (#{state.target.type}).

    ## Investigation Summary
    - **Target**: #{state.target.query}
    - **Type**: #{state.target.type}
    - **Sources**: #{length(state.sources)}
    - **Findings**: #{length(state.findings)}
    - **Session ID**: #{state.id}

    ## Risk Assessment
    #{risk_summary_text(state.findings)}

    ## Identifiers
    #{identifiers_text(state.target.identifiers)}
    """

    risk_level = calculate_risk_level(state.findings)

    attrs = %{
      description: description,
      status: :active,
      risk_level: risk_level,
      entity_ids: [state.entity_id],
      tags: ["auto-created", "investigation", to_string(state.target.type)],
      metadata: %{
        "session_id" => state.id,
        "target_query" => state.target.query,
        "target_type" => to_string(state.target.type),
        "findings_count" => length(state.findings)
      }
    }

    case PrismaticDd.create_case(case_name, attrs) do
      {:ok, case_data} ->
        Logger.info("[DD.Session] Created case #{case_data.id} for session #{state.id}")
        broadcast(state.id, {:case_created, case_data.id})
        %{state | case_id: case_data.id}

      {:error, reason} ->
        Logger.error("[DD.Session] Failed to create case: #{inspect(reason)}")
        state
    end
  end

  @spec calculate_risk_level([map()]) :: PrismaticDd.Case.risk_level()
  defp calculate_risk_level([]), do: :low

  defp calculate_risk_level(findings) do
    risk_counts =
      findings
      |> Enum.group_by(& &1.risk_level)
      |> Enum.map(fn {level, items} -> {level, length(items)} end)
      |> Enum.into(%{})

    cond do
      Map.get(risk_counts, :critical, 0) > 0 -> :critical
      Map.get(risk_counts, :high, 0) > 2 -> :high
      Map.get(risk_counts, :high, 0) > 0 -> :medium
      Map.get(risk_counts, :medium, 0) > 3 -> :medium
      true -> :low
    end
  end

  @spec risk_summary_text([map()]) :: String.t()
  defp risk_summary_text([]), do: "No findings."

  defp risk_summary_text(findings) do
    risk_counts =
      findings
      |> Enum.group_by(& &1.risk_level)
      |> Enum.map(fn {level, items} -> {level, length(items)} end)
      |> Enum.into(%{})

    [
      if(critical = Map.get(risk_counts, :critical), do: "- **Critical**: #{critical}\n", else: ""),
      if(high = Map.get(risk_counts, :high), do: "- **High**: #{high}\n", else: ""),
      if(medium = Map.get(risk_counts, :medium), do: "- **Medium**: #{medium}\n", else: ""),
      if(low = Map.get(risk_counts, :low), do: "- **Low**: #{low}\n", else: "")
    ]
    |> Enum.join()
    |> String.trim()
  end

  @spec identifiers_text(map()) :: String.t()
  defp identifiers_text(identifiers) when map_size(identifiers) == 0 do
    "No identifiers extracted."
  end

  defp identifiers_text(identifiers) do
    identifiers
    |> Enum.map(fn {key, value} -> "- **#{key}**: #{value}" end)
    |> Enum.join("\n")
  end

  @spec maybe_complete(session_state()) :: session_state()
  defp maybe_complete(state) do
    all_done =
      Enum.all?(state.source_progress, fn {_mod, status} ->
        status == :done or match?({:error, _}, status)
      end)

    if all_done do
      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

      # Check if any succeeded
      any_success =
        Enum.any?(state.source_progress, fn {_mod, status} -> status == :done end)

      status = if any_success, do: :completed, else: :failed

      summary = build_summary(state)

      # Create case if requested
      state =
        if state.create_case and state.entity_id and status == :completed do
          create_case_for_session(state)
        else
          state
        end

      # Add created_case_id to summary
      summary = Map.put(summary, :created_case_id, state.case_id)

      broadcast(state.id, {:session_completed, summary})

      state = %{state | status: status, completed_at: completed_at}

      Logger.info(
        "[DD.Session] Session #{state.id} #{status}: #{length(state.findings)} findings from #{map_size(state.source_progress)} sources"
      )

      # Persist to PostgreSQL asynchronously (best-effort, non-blocking)
      persist_async(state)

      state
    else
      state
    end
  end

  @spec build_summary(session_state()) :: map()
  defp build_summary(state) do
    successful =
      state.source_progress
      |> Enum.filter(fn {_mod, status} -> status == :done end)
      |> Enum.map(fn {mod, _} -> mod end)

    failed =
      state.source_progress
      |> Enum.filter(fn {_mod, status} -> match?({:error, _}, status) end)
      |> Enum.map(fn {mod, {:error, reason}} -> {mod, reason} end)

    %{
      session_id: state.id,
      target: state.target,
      entity_id: state.entity_id,
      total_findings: length(state.findings),
      successful_sources: successful,
      failed_sources: failed,
      duration_ms: duration_ms(state.started_at, state.completed_at || DateTime.utc_now())
    }
  end

  @spec duration_ms(DateTime.t() | nil, DateTime.t()) :: non_neg_integer()
  defp duration_ms(nil, _), do: 0

  defp duration_ms(started, completed) do
    DateTime.diff(completed, started, :millisecond)
  end

  @spec persist_async(session_state()) :: :ok
  defp persist_async(state) do
    Task.start(fn ->
      case PrismaticDd.Persistence.persist_session(state) do
        {:ok, _record} ->
          Logger.info("[DD.Session] Persisted session #{state.id} to database")

        {:error, reason} ->
          Logger.warning("[DD.Session] Failed to persist session #{state.id}: #{inspect(reason)}")
      end
    end)

    :ok
  end

  @spec broadcast(String.t(), term()) :: :ok
  defp broadcast(session_id, message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic(session_id), message)
  end

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    Ecto.UUID.generate()
  end
end
