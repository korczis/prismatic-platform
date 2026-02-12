defmodule PrismaticDd.SessionSupervisor do
  @moduledoc """
  DynamicSupervisor for managing DD investigation sessions.

  Each investigation session runs as a supervised GenServer process.
  Sessions are created on-demand and cleaned up after completion.

  ## Usage

      # Start a new investigation session
      {:ok, pid, session_id} = SessionSupervisor.start_session(
        target: %{type: :company, query: "12345678", identifiers: %{"ico" => "12345678"}, display_name: "Company ICO 12345678"}
      )

      # List active sessions
      SessionSupervisor.active_sessions()

      # Stop a session
      SessionSupervisor.stop_session(session_id)
  """

  use DynamicSupervisor

  alias PrismaticDd.Session

  @doc """
  Starts the SessionSupervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    DynamicSupervisor.init(strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end

  @doc """
  Starts a new investigation session under supervision.

  ## Options

  All options are passed to `Session.start_link/1`:
  - `:target` (required) - Resolved target from TargetResolver
  - `:sources` - List of source modules
  - `:case_id` - Existing case to attach to
  - `:id` - Session ID (auto-generated if omitted)

  ## Returns

  - `{:ok, pid, session_id}` - Session started successfully
  - `{:error, reason}` - Failed to start session
  """
  @spec start_session(keyword()) :: {:ok, pid(), String.t()} | {:error, term()}
  def start_session(opts) do
    session_id = Keyword.get_lazy(opts, :id, &Ecto.UUID.generate/0)
    opts = Keyword.put(opts, :id, session_id)

    child_spec = %{
      id: session_id,
      start: {Session, :start_link, [opts]},
      restart: :temporary,
      type: :worker
    }

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        {:ok, pid, session_id}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Stops a running session.
  """
  @spec stop_session(String.t()) :: :ok | {:error, :not_found}
  def stop_session(session_id) do
    case Session.lookup(session_id) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Returns a list of all active session IDs.
  """
  @spec active_sessions() :: [String.t()]
  def active_sessions do
    DynamicSupervisor.which_children(__MODULE__)
    |> Enum.filter(fn {_, pid, _, _} -> is_pid(pid) end)
    |> Enum.map(fn {_, pid, _, _} ->
      try do
        Session.session_id(pid)
      catch
        :exit, _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Returns the count of active sessions.
  """
  @spec active_count() :: non_neg_integer()
  def active_count do
    DynamicSupervisor.count_children(__MODULE__).active
  end
end
