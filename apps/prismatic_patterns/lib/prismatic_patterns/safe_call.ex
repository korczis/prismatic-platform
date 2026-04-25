defmodule PrismaticPatterns.SafeCall do
  @moduledoc """
  Defensive Service Call Pattern - Safe calls to optional services.

  Prevents crashes when calling services that may not be available or responsive.
  Implements the pattern observed in SelfHealingCoordinator:
  Process.whereis → Task.async → Task.yield(timeout) → handle timeout

  ## Usage

  ```elixir
  # Call a service function safely
  case SafeCall.call_if_alive(MyService, :process_data, [data], 5000) do
    {:ok, result} -> handle_success(result)
    {:error, :not_running} -> log_service_unavailable()
    {:error, :timeout} -> handle_timeout()
    {:error, reason} -> handle_error(reason)
  end

  # Call with default timeout (30s)
  SafeCall.call_if_alive(MyService, :health_check, [])

  # Call a GenServer safely
  SafeCall.call_genserver_if_alive(MyGenServer, :get_state, [], 2000)
  ```
  """

  require Logger

  @default_timeout 30_000

  @doc """
  Calls a function on a service if the service process is alive.

  Returns:
  - `{:ok, result}` if the call succeeded
  - `{:error, :not_running}` if the service process is not alive
  - `{:error, :timeout}` if the call timed out
  - `{:error, reason}` for other errors

  ## Parameters
  - `service_module` - Module name or process name/pid to check
  - `function` - Function atom to call
  - `args` - Arguments list for the function
  - `timeout` - Timeout in milliseconds (default: 30s)
  """
  @spec call_if_alive(module() | atom() | pid(), atom(), list(), pos_integer()) ::
          {:ok, term()} | {:error, :not_running | :timeout | term()}
  def call_if_alive(service_module, function, args \\ [], timeout \\ @default_timeout)

  def call_if_alive(service_module, function, args, timeout)
      when is_atom(service_module) and is_atom(function) and is_list(args) and
             is_integer(timeout) and timeout > 0 do
    case Process.whereis(service_module) do
      nil ->
        Logger.debug("Service #{service_module} not running")
        {:error, :not_running}

      pid when is_pid(pid) ->
        call_with_timeout(service_module, function, args, timeout)
    end
  end

  def call_if_alive(pid, function, args, timeout)
      when is_pid(pid) and is_atom(function) and is_list(args) and
             is_integer(timeout) and timeout > 0 do
    if Process.alive?(pid) do
      call_with_timeout(pid, function, args, timeout)
    else
      Logger.debug("Process #{inspect(pid)} not alive")
      {:error, :not_running}
    end
  end

  @doc """
  Calls a GenServer function if the GenServer process is alive.

  Uses GenServer.call/3 with timeout handling.
  """
  @spec call_genserver_if_alive(module() | atom() | pid(), term(), list(), pos_integer()) ::
          {:ok, term()} | {:error, :not_running | :timeout | term()}
  def call_genserver_if_alive(server, request, _args \\ [], timeout \\ @default_timeout) do
    case Process.whereis(server) do
      nil ->
        Logger.debug("GenServer #{server} not running")
        {:error, :not_running}

      pid when is_pid(pid) ->
        try do
          result = GenServer.call(server, request, timeout)
          {:ok, result}
        catch
          :exit, {:timeout, _} ->
            Logger.warning("GenServer #{server} call timed out after #{timeout}ms")
            {:error, :timeout}

          :exit, reason ->
            Logger.warning("GenServer #{server} call failed: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  @doc """
  Calls multiple services concurrently and returns successful results.

  Useful for gathering data from multiple optional services.
  """
  @spec call_multiple_if_alive([{module() | atom() | pid(), atom(), list()}], pos_integer()) ::
          %{optional(module() | atom() | pid()) => {:ok, term()} | {:error, term()}}
  def call_multiple_if_alive(calls, timeout \\ @default_timeout) when is_list(calls) do
    calls
    |> Task.async_stream(
      fn {service, function, args} ->
        {service, call_if_alive(service, function, args, timeout)}
      end,
      timeout: timeout + 1000,
      on_timeout: :kill_task
    )
    |> Enum.reduce(%{}, fn
      {:ok, {service, result}}, acc -> Map.put(acc, service, result)
      {:exit, :timeout}, acc -> acc
    end)
  end

  # Private implementation

  defp call_with_timeout(service_module, function, args, timeout) do
    task =
      Task.async(fn ->
        apply(service_module, function, args)
      end)

    case Task.yield(task, timeout) do
      {:ok, result} ->
        Task.shutdown(task, :brutal_kill)
        {:ok, result}

      nil ->
        Logger.warning(
          "Call to #{service_module}.#{function}/#{length(args)} timed out after #{timeout}ms"
        )

        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}
    end
  rescue
    error ->
      Logger.error("Error calling #{service_module}.#{function}/#{length(args)}: #{inspect(error)}")
      {:error, error}
  end
end
