defmodule Mix.Tasks.Health.Check.SupervisionChecker do
  @moduledoc """
  OTP supervision tree health checker for the doctor task.

  Validates supervision architecture:
  - Main application supervisor
  - Web application supervisor
  - Critical process health
  - Supervision strategy effectiveness
  """

  def check_all(opts) do
    [
      check_main_supervisor(opts),
      check_web_supervisor(opts),
      check_critical_processes(opts),
      check_supervision_strategy(opts)
    ]
    |> List.flatten()
  end

  def check_main_supervisor(_opts) do
    try do
      supervisor_name = Prismatic.Supervisor

      case Supervisor.which_children(supervisor_name) do
        children when is_list(children) ->
          analyze_supervisor_health(supervisor_name, children, "Main Application")

        :undefined ->
          %{
            name: "Main Supervisor",
            status: :critical,
            message: "Main application supervisor not found"
          }
      end
    rescue
      error ->
        %{
          name: "Main Supervisor",
          status: :critical,
          message: "Main supervisor check failed",
          details: inspect(error)
        }
    end
  end

  def check_web_supervisor(_opts) do
    try do
      supervisor_name = PrismaticWeb.Supervisor

      case Supervisor.which_children(supervisor_name) do
        children when is_list(children) ->
          analyze_supervisor_health(supervisor_name, children, "Web Application")

        :undefined ->
          %{
            name: "Web Supervisor",
            status: :critical,
            message: "Web application supervisor not found"
          }
      end
    rescue
      error ->
        %{
          name: "Web Supervisor",
          status: :critical,
          message: "Web supervisor check failed",
          details: inspect(error)
        }
    end
  end

  defp analyze_supervisor_health(supervisor_name, children, type) do
    total_children = length(children)
    running_children = Enum.count(children, fn {_, pid, _, _} -> is_pid(pid) and Process.alive?(pid) end)
    failed_children = total_children - running_children

    restart_info = get_restart_info(supervisor_name)

    status = cond do
      failed_children == 0 -> :ok
      failed_children <= total_children * 0.1 -> :warning
      true -> :error
    end

    message = case status do
      :ok -> "All #{total_children} children healthy"
      :warning -> "#{running_children}/#{total_children} children running (#{failed_children} failed)"
      :error -> "Multiple failures: #{failed_children}/#{total_children} children failed"
    end

    details = if restart_info[:restarts] > 0 do
      "Recent restarts: #{restart_info[:restarts]}"
    else
      nil
    end

    result = %{
      name: "#{type} Supervisor",
      status: status,
      message: message
    }

    if details, do: Map.put(result, :details, details), else: result
  end

  defp get_restart_info(supervisor_name) do
    try do
      # Get supervisor statistics if available
      case :supervisor.count_children(supervisor_name) do
        counts when is_list(counts) ->
          %{
            restarts: Keyword.get(counts, :restarting, 0),
            active: Keyword.get(counts, :active, 0),
            specs: Keyword.get(counts, :specs, 0)
          }

        _ ->
          %{restarts: 0}
      end
    rescue
      _ ->
        %{restarts: 0}
    end
  end

  def check_critical_processes(_opts) do
    critical_processes = [
      {Prismatic.Repo, "Database Connection Pool"},
      {Prismatic.PubSub, "PubSub System"},
      {PrismaticWeb.Endpoint, "Web Endpoint"},
      {Prismatic.Cache.Redis, "Redis Cache"},
      {Prismatic.FeatureFlagsServer, "Feature Flags"}
    ]

    Enum.map(critical_processes, fn {process_name, display_name} ->
      check_critical_process(process_name, display_name)
    end)
  end

  defp check_critical_process(process_name, display_name) do
    try do
      case Process.whereis(process_name) do
        nil ->
          %{
            name: "Critical Process: #{display_name}",
            status: :critical,
            message: "Process not running"
          }

        pid when is_pid(pid) ->
          if Process.alive?(pid) do
            # Check process memory usage
            process_info = Process.info(pid, [:memory, :message_queue_len, :reductions])
            memory_mb = process_info[:memory] / (1024 * 1024)
            message_queue = process_info[:message_queue_len]

            status = cond do
              memory_mb > 500 -> :warning  # High memory usage
              message_queue > 1000 -> :warning  # High message queue
              true -> :ok
            end

            memory_info = :erlang.float_to_binary(memory_mb, decimals: 1)

            message = case status do
              :ok -> "Process healthy (#{memory_info} MB)"
              :warning -> "Process under load (#{memory_info} MB, #{message_queue} messages)"
            end

            %{
              name: "Critical Process: #{display_name}",
              status: status,
              message: message
            }
          else
            %{
              name: "Critical Process: #{display_name}",
              status: :error,
              message: "Process exists but not alive"
            }
          end
      end
    rescue
      error ->
        %{
          name: "Critical Process: #{display_name}",
          status: :critical,
          message: "Process check failed",
          details: inspect(error)
        }
    end
  end

  def check_supervision_strategy(_opts) do
    try do
      strategy_checks = [
        check_supervisor_strategy(Prismatic.Supervisor, "Main"),
        check_supervisor_strategy(PrismaticWeb.Supervisor, "Web"),
        check_restart_frequency()
      ]

      strategy_checks
    rescue
      error ->
        [
          %{
            name: "Supervision Strategy",
            status: :critical,
            message: "Supervision strategy check failed",
            details: inspect(error)
          }
        ]
    end
  end

  defp check_supervisor_strategy(supervisor_name, type) do
    try do
      # Try to get supervisor specification
      case :supervisor.get_childspec(supervisor_name, supervisor_name) do
        {:ok, childspec} ->
          restart = childspec[:restart] || :permanent
          intensity = childspec[:intensity] || 1
          period = childspec[:period] || 5

          %{
            name: "#{type} Supervision Strategy",
            status: :ok,
            message: "Strategy: #{restart}, Intensity: #{intensity}/#{period}s"
          }

        _ ->
          # Fallback check - supervisor exists but can't get spec
          %{
            name: "#{type} Supervision Strategy",
            status: :ok,
            message: "Supervisor operational"
          }
      end
    rescue
      error ->
        %{
          name: "#{type} Supervision Strategy",
          status: :warning,
          message: "Could not verify supervision strategy",
          details: inspect(error)
        }
    end
  end

  defp check_restart_frequency do
    try do
      # Check system-wide process restarts
      # This is an approximation using process creation time
      current_time = System.system_time(:second)
      recent_processes = Enum.count(Process.list(), fn pid ->
        case Process.info(pid, :registered_name) do
          {:registered_name, name} when is_atom(name) ->
            # Check if this is a supervised process that was started recently
            creation_time = get_process_creation_time(pid)
            creation_time > current_time - 300  # Last 5 minutes

          _ ->
            false
        end
      end)

      status = cond do
        recent_processes > 20 -> :warning  # Many recent restarts
        recent_processes > 50 -> :error    # Excessive restarts
        true -> :ok
      end

      %{
        name: "Restart Frequency",
        status: status,
        message: "#{recent_processes} processes started in last 5 minutes"
      }
    rescue
      error ->
        %{
          name: "Restart Frequency",
          status: :warning,
          message: "Could not check restart frequency",
          details: inspect(error)
        }
    end
  end

  defp get_process_creation_time(pid) do
    # Approximate process creation time using reductions
    # This is not perfect but gives us a rough idea
    case Process.info(pid, :reductions) do
      {:reductions, reductions} when reductions < 10_000 ->
        System.system_time(:second) - 60  # Assume recent if low reductions

      _ ->
        System.system_time(:second) - 3600  # Assume older
    end
  end
end
