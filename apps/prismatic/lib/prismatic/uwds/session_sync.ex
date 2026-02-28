defmodule Prismatic.UWDS.SessionSync do
  @moduledoc """
  Cross-provider session state synchronization for UWDS.

  Manages session state that can be shared between different LLM providers
  (Claude, Gemini, Zed) to enable seamless handoffs and continuity.

  ## Usage

      # Acquire session for current provider
      {:ok, state} = Prismatic.UWDS.SessionSync.acquire_session(:claude)

      # Update session state
      :ok = Prismatic.UWDS.SessionSync.update_state(%{mission: %{status: "in_progress"}})

      # Release session
      :ok = Prismatic.UWDS.SessionSync.release_session()

      # Handoff to another provider
      {:ok, summary} = Prismatic.UWDS.SessionSync.handoff_to(:gemini)

  """

  use GenServer
  require Logger

  alias Prismatic.UWDS.Loader

  @sync_path ".aiad/sync"
  @lock_file ".aiad/sync/.session.lock"
  @heartbeat_interval 60_000
  @stale_timeout 300_000

  # ============================================================================
  # Client API
  # ============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Acquires session ownership for a provider.
  """
  @spec acquire_session(atom()) :: {:ok, map()} | {:error, term()}
  def acquire_session(provider) do
    GenServer.call(__MODULE__, {:acquire_session, provider}, 10_000)
  end

  @doc """
  Releases current session and saves state.
  """
  @spec release_session() :: :ok | {:error, term()}
  def release_session do
    GenServer.call(__MODULE__, :release_session, 10_000)
  end

  @doc """
  Updates session state with new data.
  """
  @spec update_state(map()) :: :ok | {:error, term()}
  def update_state(updates) when is_map(updates) do
    GenServer.call(__MODULE__, {:update_state, updates}, 5_000)
  end

  @doc """
  Gets current session state.
  """
  @spec get_state() :: {:ok, map()} | {:error, :no_session}
  def get_state do
    GenServer.call(__MODULE__, :get_state, 5_000)
  end

  @doc """
  Adds an action to the session log.
  """
  @spec log_action(String.t(), String.t(), [String.t()]) :: :ok
  def log_action(type, description, files_affected \\ []) do
    GenServer.cast(__MODULE__, {:log_action, type, description, files_affected})
  end

  @doc """
  Adds a deliverable to the session.
  """
  @spec add_deliverable(String.t(), String.t(), String.t()) :: :ok
  def add_deliverable(name, type, path) do
    GenServer.cast(__MODULE__, {:add_deliverable, name, type, path})
  end

  @doc """
  Initiates handoff to another provider.
  """
  @spec handoff_to(atom()) :: {:ok, String.t()} | {:error, term()}
  def handoff_to(target_provider) do
    GenServer.call(__MODULE__, {:handoff_to, target_provider}, 10_000)
  end

  @doc """
  Checks if session is active.
  """
  @spec session_active?() :: boolean()
  def session_active? do
    GenServer.call(__MODULE__, :session_active?, 5_000)
  end

  @doc """
  Gets the current provider.
  """
  @spec current_provider() :: atom() | nil
  def current_provider do
    GenServer.call(__MODULE__, :current_provider, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    ensure_sync_directory()

    state = %{
      provider: nil,
      session_state: nil,
      session_id: nil,
      lock_acquired: false,
      heartbeat_ref: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:acquire_session, provider}, _from, state) do
    case do_acquire_session(provider) do
      {:ok, session_state} ->
        heartbeat_ref = schedule_heartbeat()

        new_state = %{
          state
          | provider: provider,
            session_state: session_state,
            session_id: Map.get(session_state, :session_id),
            lock_acquired: true,
            heartbeat_ref: heartbeat_ref
        }

        Logger.info("Session acquired for provider: #{provider}")
        {:reply, {:ok, session_state}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:release_session, _from, state) do
    if state.lock_acquired do
      cancel_heartbeat(state.heartbeat_ref)
      do_release_session(state)

      new_state = %{
        state
        | provider: nil,
          session_state: nil,
          session_id: nil,
          lock_acquired: false,
          heartbeat_ref: nil
      }

      Logger.info("Session released")
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :no_session}, state}
    end
  end

  @impl true
  def handle_call({:update_state, updates}, _from, state) do
    if state.lock_acquired do
      new_session_state =
        deep_merge(state.session_state, updates)
        |> Map.put(:last_updated, DateTime.utc_now() |> DateTime.to_iso8601())

      case save_session_state(new_session_state) do
        :ok ->
          {:reply, :ok, %{state | session_state: new_session_state}}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, :no_session}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    if state.session_state do
      {:reply, {:ok, state.session_state}, state}
    else
      {:reply, {:error, :no_session}, state}
    end
  end

  @impl true
  def handle_call({:handoff_to, target_provider}, _from, state) do
    if state.lock_acquired do
      case do_handoff(state, target_provider) do
        {:ok, summary} ->
          cancel_heartbeat(state.heartbeat_ref)

          new_state = %{
            state
            | provider: nil,
              session_state: nil,
              lock_acquired: false,
              heartbeat_ref: nil
          }

          {:reply, {:ok, summary}, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:reply, {:error, :no_session}, state}
    end
  end

  @impl true
  def handle_call(:session_active?, _from, state) do
    {:reply, state.lock_acquired, state}
  end

  @impl true
  def handle_call(:current_provider, _from, state) do
    {:reply, state.provider, state}
  end

  @impl true
  def handle_cast({:log_action, type, description, files_affected}, state) do
    if state.lock_acquired do
      action = %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        type: type,
        description: description,
        files_affected: files_affected
      }

      actions = (Map.get(state.session_state, :actions) || []) ++ [action]
      new_session_state = Map.put(state.session_state, :actions, actions)

      save_session_state(new_session_state)
      {:noreply, %{state | session_state: new_session_state}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:add_deliverable, name, type, path}, state) do
    if state.lock_acquired do
      deliverable = %{
        name: name,
        type: type,
        path: path,
        status: "completed"
      }

      deliverables = (Map.get(state.session_state, :deliverables) || []) ++ [deliverable]
      new_session_state = Map.put(state.session_state, :deliverables, deliverables)

      save_session_state(new_session_state)
      {:noreply, %{state | session_state: new_session_state}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:heartbeat, state) do
    if state.lock_acquired do
      update_lock_heartbeat()
      heartbeat_ref = schedule_heartbeat()
      {:noreply, %{state | heartbeat_ref: heartbeat_ref}}
    else
      {:noreply, state}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp ensure_sync_directory do
    File.mkdir_p!(@sync_path)
  end

  defp do_acquire_session(provider) do
    case check_lock() do
      :free ->
        create_lock(provider)
        load_or_create_session(provider)

      {:locked, lock_provider, lock_time} ->
        if stale_lock?(lock_time) do
          Logger.warning("Clearing stale lock from #{lock_provider}")
          release_lock()
          create_lock(provider)
          load_or_create_session(provider)
        else
          {:error, {:session_locked, lock_provider}}
        end
    end
  end

  defp do_release_session(state) do
    save_session_state(state.session_state)
    release_lock()
  end

  defp do_handoff(state, target_provider) do
    summary = generate_handoff_summary(state)

    updated_state =
      state.session_state
      |> Map.put(:provider, Atom.to_string(target_provider))
      |> Map.put(:last_updated, DateTime.utc_now() |> DateTime.to_iso8601())
      |> Map.put(:handoff_from, Atom.to_string(state.provider))
      |> Map.put(:handoff_summary, summary)

    case save_session_state(updated_state) do
      :ok ->
        release_lock()
        {:ok, summary}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp check_lock do
    case File.read(@lock_file) do
      {:ok, content} ->
        case parse_lock(content) do
          {:ok, provider, timestamp} -> {:locked, provider, timestamp}
          _ -> :free
        end

      {:error, :enoent} ->
        :free

      {:error, _} ->
        :free
    end
  end

  defp parse_lock(content) do
    lines = String.split(content, "\n")

    with [provider_line | [time_line | _]] <- lines,
         "provider: " <> provider <- provider_line,
         "timestamp: " <> timestamp <- time_line,
         {:ok, datetime, _} <- DateTime.from_iso8601(timestamp) do
      {:ok, provider, datetime}
    else
      _ -> :error
    end
  end

  defp create_lock(provider) do
    content = """
    provider: #{provider}
    timestamp: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """

    File.write!(@lock_file, content)
  end

  defp release_lock do
    File.rm(@lock_file)
  end

  defp update_lock_heartbeat do
    case File.read(@lock_file) do
      {:ok, content} ->
        [provider_line | _] = String.split(content, "\n")

        new_content = """
        #{provider_line}
        timestamp: #{DateTime.utc_now() |> DateTime.to_iso8601()}
        """

        File.write!(@lock_file, new_content)

      _ ->
        :ok
    end
  end

  defp stale_lock?(lock_time) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, lock_time, :millisecond)
    diff > @stale_timeout
  end

  defp load_or_create_session(provider) do
    case Loader.load_session_state() do
      {:ok, state} ->
        updated_state =
          state
          |> Map.put(:provider, Atom.to_string(provider))
          |> Map.put(:last_updated, DateTime.utc_now() |> DateTime.to_iso8601())

        {:ok, updated_state}

      {:error, {:file_not_found, _}} ->
        create_new_session(provider)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_new_session(provider) do
    session_id = "#{Date.utc_today()}-#{:rand.uniform(9999)}"

    state = %{
      session_id: session_id,
      provider: Atom.to_string(provider),
      started_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      last_updated: DateTime.utc_now() |> DateTime.to_iso8601(),
      mission: %{
        description: "",
        status: "active",
        progress_percent: 0
      },
      context: %{
        loaded_chunks: [],
        loaded_files: []
      },
      actions: [],
      deliverables: [],
      quality_state: %{
        qdp_start: 0,
        qdp_current: 0,
        qdp_eliminated: 0,
        quality_score: 0,
        perfect_domains: 0
      },
      next_steps: []
    }

    case save_session_state(state) do
      :ok -> {:ok, state}
      {:error, reason} -> {:error, reason}
    end
  end

  defp save_session_state(state) do
    Loader.save_session_state(state)
  end

  defp generate_handoff_summary(state) do
    session = state.session_state
    actions = Map.get(session, :actions) || []
    recent_actions = Enum.take(actions, -10)

    """
    ## Session Handoff Summary

    **From Provider**: #{state.provider}
    **Session ID**: #{Map.get(session, :session_id)}
    **Started**: #{Map.get(session, :started_at)}

    ### Mission
    #{Map.get(session, :mission)[:description] || "No mission set"}
    **Status**: #{Map.get(session, :mission)[:status]}
    **Progress**: #{Map.get(session, :mission)[:progress_percent]}%

    ### Recent Actions (Last 10)
    #{format_actions(recent_actions)}

    ### Deliverables
    #{format_deliverables(Map.get(session, :deliverables) || [])}

    ### Next Steps
    #{format_next_steps(Map.get(session, :next_steps) || [])}

    ### Quality State
    - QDP Eliminated: #{Map.get(session, :quality_state)[:qdp_eliminated]}
    - Quality Score: #{Map.get(session, :quality_state)[:quality_score]}/100
    """
  end

  defp format_actions(actions) do
    actions
    |> Enum.map(fn a -> "- #{Map.get(a, :timestamp)}: #{Map.get(a, :description)}" end)
    |> Enum.join("\n")
  end

  defp format_deliverables(deliverables) do
    deliverables
    |> Enum.map(fn d -> "- #{Map.get(d, :name)} (#{Map.get(d, :type)}): #{Map.get(d, :path)}" end)
    |> Enum.join("\n")
  end

  defp format_next_steps(steps) do
    steps
    |> Enum.with_index(1)
    |> Enum.map(fn {s, i} -> "#{i}. #{Map.get(s, :description)}" end)
    |> Enum.join("\n")
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp cancel_heartbeat(nil), do: :ok
  defp cancel_heartbeat(ref), do: Process.cancel_timer(ref)

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn
      _k, l, r when is_map(l) and is_map(r) -> deep_merge(l, r)
      _k, _l, r -> r
    end)
  end

  defp deep_merge(_left, right), do: right
end
