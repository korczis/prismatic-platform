defmodule PrismaticEvil.ResearchCoordinator do
  @moduledoc """
  Coordinates research simulations and analysis workflows.

  Manages concurrent analysis tasks, tracks research sessions,
  and aggregates results across multiple detection domains.

  ## Usage

      # Start a research session
      {:ok, session_id} = ResearchCoordinator.start_session(%{
        name: "Manipulation Study 2026",
        scope: [:dark_epistemic, :cognitive_warfare]
      })

      # Submit analysis task
      {:ok, task_id} = ResearchCoordinator.submit_analysis(session_id, content, opts)

      # Get session results
      {:ok, results} = ResearchCoordinator.get_results(session_id)

  """

  use GenServer

  require Logger

  alias PrismaticEvil.PatternCache

  @type session_id :: String.t()
  @type task_id :: String.t()

  @type session :: %{
          id: session_id(),
          name: String.t(),
          scope: [atom()],
          started_at: DateTime.t(),
          status: :active | :completed | :cancelled,
          tasks: %{task_id() => task_state()},
          results: [map()]
        }

  @type task_state :: %{
          id: task_id(),
          status: :pending | :running | :completed | :failed,
          submitted_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          result: term() | nil,
          error: term() | nil
        }

  # Client API

  @doc """
  Starts the research coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new research session.

  ## Options

    * `:name` - Session name (required)
    * `:scope` - List of domains to analyze (default: all)

  """
  @spec start_session(map()) :: {:ok, session_id()} | {:error, term()}
  def start_session(opts) do
    GenServer.call(__MODULE__, {:start_session, opts})
  end

  @doc """
  Submits content for analysis within a session.
  """
  @spec submit_analysis(session_id(), term(), keyword()) :: {:ok, task_id()} | {:error, term()}
  def submit_analysis(session_id, content, opts \\ []) do
    GenServer.call(__MODULE__, {:submit_analysis, session_id, content, opts})
  end

  @doc """
  Gets results for a session.
  """
  @spec get_results(session_id()) :: {:ok, [map()]} | {:error, term()}
  def get_results(session_id) do
    GenServer.call(__MODULE__, {:get_results, session_id})
  end

  @doc """
  Gets the status of a specific task.
  """
  @spec get_task_status(session_id(), task_id()) :: {:ok, task_state()} | {:error, term()}
  def get_task_status(session_id, task_id) do
    GenServer.call(__MODULE__, {:get_task_status, session_id, task_id})
  end

  @doc """
  Completes a research session.
  """
  @spec complete_session(session_id()) :: {:ok, session()} | {:error, term()}
  def complete_session(session_id) do
    GenServer.call(__MODULE__, {:complete_session, session_id})
  end

  @doc """
  Lists all active sessions.
  """
  @spec list_sessions() :: [session()]
  def list_sessions do
    GenServer.call(__MODULE__, :list_sessions)
  end

  @doc """
  Gets coordinator statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("[ResearchCoordinator] Initialized")

    {:ok,
     %{
       sessions: %{},
       total_sessions: 0,
       total_analyses: 0
     }}
  end

  @impl true
  def handle_call({:start_session, opts}, _from, state) do
    name = Map.get(opts, :name, "Unnamed Session")

    scope =
      Map.get(opts, :scope, [
        :dark_epistemic,
        :cognitive_warfare,
        :manipulation,
        :deception,
        :exploitation
      ])

    session_id = generate_id()

    session = %{
      id: session_id,
      name: name,
      scope: scope,
      started_at: DateTime.utc_now(),
      status: :active,
      tasks: %{},
      results: []
    }

    new_sessions = Map.put(state.sessions, session_id, session)

    Logger.info("[ResearchCoordinator] Started session: #{name} (#{session_id})")

    {:reply, {:ok, session_id},
     %{state | sessions: new_sessions, total_sessions: state.total_sessions + 1}}
  end

  @impl true
  def handle_call({:submit_analysis, session_id, content, opts}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      %{status: :completed} ->
        {:reply, {:error, :session_completed}, state}

      session ->
        task_id = generate_id()

        task = %{
          id: task_id,
          status: :pending,
          submitted_at: DateTime.utc_now(),
          completed_at: nil,
          result: nil,
          error: nil
        }

        # Start async analysis
        coordinator_pid = self()

        Task.Supervisor.async_nolink(
          PrismaticEvil.AnalysisSupervisor,
          fn ->
            result = run_analysis(content, session.scope, opts)
            send(coordinator_pid, {:task_completed, session_id, task_id, result})
          end
        )

        updated_session = %{session | tasks: Map.put(session.tasks, task_id, task)}
        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {:reply, {:ok, task_id},
         %{state | sessions: new_sessions, total_analyses: state.total_analyses + 1}}
    end
  end

  @impl true
  def handle_call({:get_results, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :session_not_found}, state}
      session -> {:reply, {:ok, session.results}, state}
    end
  end

  @impl true
  def handle_call({:get_task_status, session_id, task_id}, _from, state) do
    with %{} = session <- Map.get(state.sessions, session_id),
         %{} = task <- Map.get(session.tasks, task_id) do
      {:reply, {:ok, task}, state}
    else
      nil -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:complete_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        completed_session = %{session | status: :completed}
        new_sessions = Map.put(state.sessions, session_id, completed_session)
        Logger.info("[ResearchCoordinator] Completed session: #{session.name} (#{session_id})")
        {:reply, {:ok, completed_session}, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_call(:list_sessions, _from, state) do
    sessions = Map.values(state.sessions)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    active_count = Enum.count(state.sessions, fn {_id, s} -> s.status == :active end)

    stats = %{
      total_sessions: state.total_sessions,
      active_sessions: active_count,
      total_analyses: state.total_analyses,
      cache_stats: PatternCache.stats()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info({:task_completed, session_id, task_id, result}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        {status, completed_task, new_results} =
          case result do
            {:ok, analysis_result} ->
              updated_task = %{
                Map.get(session.tasks, task_id)
                | status: :completed,
                  completed_at: DateTime.utc_now(),
                  result: analysis_result
              }

              {:completed, updated_task, [analysis_result | session.results]}

            {:error, error} ->
              updated_task = %{
                Map.get(session.tasks, task_id)
                | status: :failed,
                  completed_at: DateTime.utc_now(),
                  error: error
              }

              {:failed, updated_task, session.results}
          end

        Logger.debug("[ResearchCoordinator] Task #{task_id} #{status}")

        updated_session = %{
          session
          | tasks: Map.put(session.tasks, task_id, completed_task),
            results: new_results
        }

        new_sessions = Map.put(state.sessions, session_id, updated_session)
        {:noreply, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Task supervisor handles task crashes
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp run_analysis(content, scope, opts) do
    # Check cache first
    cache_key = :crypto.hash(:sha256, :erlang.term_to_binary({content, scope, opts})) |> Base.encode16()

    PatternCache.get_or_compute(cache_key, fn ->
      PrismaticEvil.analyze(content, Keyword.merge([depth: :standard, domains: scope], opts))
    end)
  end
end
