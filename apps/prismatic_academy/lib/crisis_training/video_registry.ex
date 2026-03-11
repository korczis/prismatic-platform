defmodule CrisisTraining.VideoRegistry do
  @moduledoc """
  Registry for video scenario engine processes.

  Provides process discovery and management for video scenario engines,
  allowing one engine per user with automatic cleanup and health monitoring.

  ## Usage

      # The registry is automatically started by the application supervisor

      # Look up a video engine for a user
      case Registry.lookup(CrisisTraining.VideoRegistry, user_id) do
        [{pid, _metadata}] -> {:ok, pid}
        [] -> {:error, :not_found}
      end

      # Register a new video engine
      Registry.register(CrisisTraining.VideoRegistry, user_id, %{
        started_at: DateTime.utc_now(),
        scenario_id: scenario_id
      })
  """

  @doc """
  Child specification for starting the registry under a supervisor.
  """
  def child_spec(_opts) do
    Registry.child_spec(
      keys: :unique,
      name: __MODULE__,
      partitions: System.schedulers_online()
    )
  end

  @doc """
  Start the registry process.
  """
  def start_link(opts \\ []) do
    Registry.start_link(
      [
        keys: :unique,
        name: __MODULE__,
        partitions: System.schedulers_online()
      ] ++ opts
    )
  end

  @doc """
  Register a video scenario engine for a user.
  """
  def register(user_id, scenario_id, opts \\ []) do
    metadata =
      %{
        started_at: DateTime.utc_now(),
        scenario_id: scenario_id,
        user_id: user_id,
        last_activity: DateTime.utc_now()
      }
      |> Map.merge(Enum.into(opts, %{}))

    Registry.register(__MODULE__, user_id, metadata)
  end

  @doc """
  Look up a video scenario engine for a user.
  """
  def lookup(user_id) do
    case Registry.lookup(__MODULE__, user_id) do
      [{pid, metadata}] ->
        {:ok, pid, metadata}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Update metadata for a registered process.
  """
  def update_metadata(user_id, updates) do
    Registry.update_value(__MODULE__, user_id, fn metadata ->
      Map.merge(metadata, updates)
    end)
  end

  @doc """
  Get all registered video scenario engines.
  """
  def list_all() do
    Registry.select(__MODULE__, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
  end

  @doc """
  Get count of active video scenario engines.
  """
  def count() do
    Registry.count(__MODULE__)
  end

  @doc """
  Check if a user has an active video scenario engine.
  """
  def exists?(user_id) do
    case lookup(user_id) do
      {:ok, _pid, _metadata} -> true
      {:error, :not_found} -> false
    end
  end

  @doc """
  Get metadata for a user's video scenario engine without the PID.
  """
  def get_metadata(user_id) do
    case lookup(user_id) do
      {:ok, _pid, metadata} -> {:ok, metadata}
      {:error, :not_found} -> {:error, :not_found}
    end
  end

  @doc """
  Update last activity timestamp for a user's engine.
  """
  def update_activity(user_id) do
    update_metadata(user_id, %{last_activity: DateTime.utc_now()})
  end

  @doc """
  Find inactive engines that haven't been used recently.
  """
  def find_inactive(threshold_minutes \\ 30) do
    threshold = DateTime.add(DateTime.utc_now(), -threshold_minutes, :minute)

    list_all()
    |> Enum.filter(fn {_user_id, _pid, metadata} ->
      case metadata do
        %{last_activity: last_activity} ->
          DateTime.compare(last_activity, threshold) == :lt

        _ ->
          # If no last_activity, use started_at
          case metadata do
            %{started_at: started_at} ->
              DateTime.compare(started_at, threshold) == :lt

            _ ->
              # No timestamp info, consider inactive
              true
          end
      end
    end)
  end

  @doc """
  Clean up inactive engines.
  """
  def cleanup_inactive(threshold_minutes \\ 30) do
    inactive_engines = find_inactive(threshold_minutes)

    Enum.each(inactive_engines, fn {user_id, pid, metadata} ->
      try do
        # Gracefully stop the process
        GenServer.stop(pid, :normal)

        # Log cleanup
        require Logger

        Logger.info("Cleaned up inactive video scenario engine", %{
          user_id: user_id,
          scenario_id: Map.get(metadata, :scenario_id),
          inactive_duration: threshold_minutes
        })

        # Emit telemetry
        :telemetry.execute(
          [:crisis_training, :video_registry, :cleanup],
          %{count: 1},
          %{
            user_id: user_id,
            reason: :inactive,
            threshold_minutes: threshold_minutes
          }
        )
      rescue
        e ->
          require Logger

          Logger.warning("Failed to cleanup video scenario engine", %{
            user_id: user_id,
            error: inspect(e)
          })
      end
    end)

    length(inactive_engines)
  end

  @doc """
  Get registry statistics.
  """
  def stats() do
    all_engines = list_all()

    scenario_counts =
      all_engines
      |> Enum.map(fn {_user_id, _pid, metadata} -> Map.get(metadata, :scenario_id) end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    now = DateTime.utc_now()

    session_durations =
      all_engines
      |> Enum.map(fn {_user_id, _pid, metadata} ->
        case Map.get(metadata, :started_at) do
          nil -> 0
          started_at -> DateTime.diff(now, started_at, :second)
        end
      end)

    %{
      total_engines: length(all_engines),
      scenario_counts: scenario_counts,
      average_session_duration:
        if(length(session_durations) > 0,
          do: Enum.sum(session_durations) / length(session_durations),
          else: 0
        ),
      longest_session:
        if(length(session_durations) > 0, do: Enum.max(session_durations), else: 0),
      registry_memory_usage: :erts_debug.size(__MODULE__) * :erlang.system_info(:wordsize)
    }
  end

  @doc """
  Monitor a video scenario engine process.

  Sets up monitoring and automatic cleanup when the process dies.
  """
  def monitor(user_id) do
    case lookup(user_id) do
      {:ok, pid, _metadata} ->
        ref = Process.monitor(pid)
        {:ok, ref}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Dispatch a message to a user's video scenario engine.
  """
  def dispatch(user_id, message) do
    case lookup(user_id) do
      {:ok, pid, _metadata} ->
        send(pid, message)
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Dispatch a GenServer call to a user's video scenario engine.
  """
  def call(user_id, message, timeout \\ 5000) do
    case lookup(user_id) do
      {:ok, pid, _metadata} ->
        GenServer.call(pid, message, timeout)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Dispatch a GenServer cast to a user's video scenario engine.
  """
  def cast(user_id, message) do
    case lookup(user_id) do
      {:ok, pid, _metadata} ->
        GenServer.cast(pid, message)
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Get health status of all registered engines.
  """
  def health_check() do
    all_engines = list_all()

    health_results =
      all_engines
      |> Enum.map(fn {user_id, pid, metadata} ->
        health_status =
          try do
            # Check if process is alive
            if Process.alive?(pid) do
              # Try to get state from the engine
              case GenServer.call(pid, :get_state, 1000) do
                %{} -> :healthy
                _ -> :degraded
              end
            else
              :dead
            end
          rescue
            _ -> :unreachable
          catch
            :exit, _ -> :timeout
          end

        %{
          user_id: user_id,
          pid: pid,
          status: health_status,
          scenario_id: Map.get(metadata, :scenario_id),
          started_at: Map.get(metadata, :started_at),
          last_activity: Map.get(metadata, :last_activity)
        }
      end)

    healthy_count = Enum.count(health_results, &(&1.status == :healthy))
    total_count = length(health_results)

    %{
      total_engines: total_count,
      healthy_engines: healthy_count,
      health_percentage: if(total_count > 0, do: healthy_count / total_count * 100, else: 100),
      engines: health_results,
      timestamp: DateTime.utc_now()
    }
  end
end
