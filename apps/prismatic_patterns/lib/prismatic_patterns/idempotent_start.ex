defmodule PrismaticPatterns.IdempotentStart do
  @moduledoc """
  Idempotent Start Pattern - Safe restarts of shared infrastructure.

  Handles both `{:ok, pid}` and `{:error, {:already_started, pid}}` responses
  from supervision trees. Prevents crashes during hot code reloads and
  ensures services can be safely restarted multiple times.

  Based on the pattern observed in start_pubsub/0 handling.

  ## Usage

  ```elixir
  # Start a service idempotently
  case IdempotentStart.start_service(MyWorker, []) do
    {:ok, pid} -> Logger.info("Service started: \#{inspect(pid)}")
    {:already_started, pid} -> Logger.info("Service already running: \#{inspect(pid)}")
    {:error, reason} -> Logger.error("Failed to start service: \#{inspect(reason)}")
  end

  # Start multiple services
  services = [
    {MyWorker, []},
    {AnotherService, [name: :another]},
    {ThirdService, [timeout: 5000]}
  ]
  IdempotentStart.start_services(services)

  # Start with supervision
  IdempotentStart.start_supervised(MyWorker, [], MySupervisor)
  ```

  ## Shared Infrastructure

  This pattern is especially useful for:
  - ETS tables
  - Registry processes
  - PubSub systems
  - Shared caches
  - Global state managers
  """

  require Logger

  @type start_result ::
          {:ok, pid()}
          | {:already_started, pid()}
          | {:error, term()}

  @type service_spec :: {module(), keyword()} | module()

  @doc """
  Starts a service process idempotently.

  Returns normalized result regardless of whether service was already started.
  """
  @spec start_service(module(), keyword()) :: start_result()
  def start_service(module, opts \\ []) when is_atom(module) and is_list(opts) do
    case apply(module, :start_link, [opts]) do
      {:ok, pid} ->
        Logger.debug("Started #{module}: #{inspect(pid)}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("#{module} already started: #{inspect(pid)}")
        {:already_started, pid}

      {:error, reason} = error ->
        Logger.warning("Failed to start #{module}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Starts a GenServer process idempotently.

  Uses GenServer.start_link/3 with proper error handling.
  """
  @spec start_genserver(module(), term(), keyword()) :: start_result()
  def start_genserver(module, init_arg, opts \\ []) when is_atom(module) and is_list(opts) do
    case GenServer.start_link(module, init_arg, opts) do
      {:ok, pid} ->
        Logger.debug("Started GenServer #{module}: #{inspect(pid)}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("GenServer #{module} already started: #{inspect(pid)}")
        {:already_started, pid}

      {:error, reason} = error ->
        Logger.warning("Failed to start GenServer #{module}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Starts multiple services in sequence, stopping on first failure.
  """
  @spec start_services([service_spec()]) :: {:ok, [pid()]} | {:error, term()}
  def start_services(services) when is_list(services) do
    results =
      Enum.reduce_while(services, [], fn service_spec, acc ->
        case start_single_service(service_spec) do
          {:ok, pid} -> {:cont, [pid | acc]}
          {:already_started, pid} -> {:cont, [pid | acc]}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case results do
      {:error, reason} -> {:error, reason}
      pids when is_list(pids) -> {:ok, Enum.reverse(pids)}
    end
  end

  @doc """
  Starts services concurrently, collecting all results.
  """
  @spec start_services_concurrent([service_spec()], pos_integer()) ::
          %{service_spec() => start_result()}
  def start_services_concurrent(services, timeout \\ 10_000) when is_list(services) do
    services
    |> Task.async_stream(&{&1, start_single_service(&1)}, timeout: timeout)
    |> Enum.reduce(%{}, fn
      {:ok, {service, result}}, acc -> Map.put(acc, service, result)
      {:exit, :timeout}, acc -> acc
    end)
  end

  @doc """
  Starts a service under a supervisor idempotently.
  """
  @spec start_supervised(module(), keyword(), module() | pid()) :: start_result()
  def start_supervised(module, opts, supervisor) when is_atom(module) and is_list(opts) do
    child_spec = {module, opts}

    case Supervisor.start_child(supervisor, child_spec) do
      {:ok, pid} ->
        Logger.debug("Started #{module} under #{supervisor}: #{inspect(pid)}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("#{module} already started under #{supervisor}: #{inspect(pid)}")
        {:already_started, pid}

      {:error, :already_present} ->
        # Child spec exists but process not running, restart it
        case Supervisor.restart_child(supervisor, module) do
          {:ok, pid} ->
            Logger.info("Restarted #{module} under #{supervisor}: #{inspect(pid)}")
            {:ok, pid}

          {:error, reason} = error ->
            Logger.error("Failed to restart #{module}: #{inspect(reason)}")
            error
        end

      {:error, reason} = error ->
        Logger.warning("Failed to start #{module} under #{supervisor}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Ensures a named process is running, starting it if necessary.
  """
  @spec ensure_running(atom(), module(), keyword()) :: start_result()
  def ensure_running(name, module, opts \\ []) when is_atom(name) and is_atom(module) do
    case Process.whereis(name) do
      nil ->
        start_service(module, Keyword.put(opts, :name, name))

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          Logger.debug("#{name} already running: #{inspect(pid)}")
          {:already_started, pid}
        else
          Logger.info("#{name} process died, restarting")
          start_service(module, Keyword.put(opts, :name, name))
        end
    end
  end

  @doc """
  Stops and restarts a service idempotently.
  """
  @spec restart_service(atom() | pid(), module(), keyword()) :: start_result()
  def restart_service(service, module, opts \\ []) do
    # Stop existing process if running
    case stop_service(service) do
      :ok -> start_service(module, opts)
      {:error, :not_running} -> start_service(module, opts)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Stops a service process gracefully.
  """
  @spec stop_service(atom() | pid()) :: :ok | {:error, :not_running | term()}
  def stop_service(service) when is_atom(service) do
    case Process.whereis(service) do
      nil ->
        Logger.debug("Service #{service} not running")
        {:error, :not_running}

      pid ->
        stop_service(pid)
    end
  end

  def stop_service(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      Process.exit(pid, :normal)

      # Wait for process to die
      ref = Process.monitor(pid)

      receive do
        {:DOWN, ^ref, :process, ^pid, _reason} ->
          Logger.debug("Stopped service: #{inspect(pid)}")
          :ok
      after
        5_000 ->
          Process.exit(pid, :kill)
          Logger.warning("Force killed service: #{inspect(pid)}")
          :ok
      end
    else
      {:error, :not_running}
    end
  end

  # Private helpers

  defp start_single_service({module, opts}) when is_atom(module) and is_list(opts) do
    start_service(module, opts)
  end

  defp start_single_service(module) when is_atom(module) do
    start_service(module, [])
  end
end
