defmodule PrismaticHawkeye.Enrichment.IPInfoServer do
  @moduledoc """
  GenServer wrapper for IPInfo enrichment service.

  Provides supervised, fault-tolerant access to IP and company enrichment data.
  Registered with process Registry for easy discovery.

  ## Features
  - Automatic restart on crash
  - Health monitoring
  - Request tracking and metrics
  - Graceful shutdown

  ## Usage

      # Start the server (done automatically by supervision tree)
      {:ok, pid} = IPInfoServer.start_link([])

      # Get company data
      {:ok, company} = IPInfoServer.get_company("example.com")

      # Get IP info
      {:ok, ip_data} = IPInfoServer.get_ip_info("1.2.3.4")

      # Health check
      :ok = IPInfoServer.health_check()
  """

  use GenServer
  require Logger

  alias PrismaticHawkeye.Enrichment.IPInfoClient
  alias Hawkeye.Billing.EnrichmentUsage

  @registry PrismaticHawkeye.Registry
  @process_name :ipinfo_server

  # Client API

  @doc """
  Starts the IPInfo server and links it to the current process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.start_link(arg_1)
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.start_link(arg_2)
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = opts[:name] || via_tuple()
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets company information for a domain.

  ## Parameters
  - domain: Domain to get company info for
  - opts: Options including workspace_id for billing

  ## Examples
      # With billing integration
      {:ok, company} = IPInfoServer.get_company("example.com", workspace_id: "ws_123")

      # Without billing (defaults to system workspace)
      {:ok, company} = IPInfoServer.get_company("example.com")
  """
  @spec get_company(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets company given domain.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_company(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_company(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_company(arg_3, arg_3)
    {:ok, result}
  """
  def get_company(domain, opts \\ []) do
    workspace_id = Keyword.get(opts, :workspace_id, "system")
    GenServer.call(via_tuple(), {:get_company, domain, workspace_id})
  catch
    :exit, {:noproc, _} ->
      {:error, :service_unavailable}
  end

  @doc """
  Gets IP intelligence data.

  ## Parameters
  - ip_address: IP address to get info for
  - opts: Options including workspace_id for billing

  ## Examples
      # With billing integration
      {:ok, ip_data} = IPInfoServer.get_ip_info("1.2.3.4", workspace_id: "ws_123")

      # Without billing (defaults to system workspace)
      {:ok, ip_data} = IPInfoServer.get_ip_info("1.2.3.4")
  """
  @spec get_ip_info(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets ip info given ip address.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_ip_info(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_ip_info(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.get_ip_info(arg_3, arg_3)
    {:ok, result}
  """
  def get_ip_info(ip_address, opts \\ []) do
    workspace_id = Keyword.get(opts, :workspace_id, "system")
    GenServer.call(via_tuple(), {:get_ip_info, ip_address, workspace_id})
  catch
    :exit, {:noproc, _} ->
      {:error, :service_unavailable}
  end

  @doc """
  Performs a health check on the service.
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    GenServer.call(via_tuple(), :health_check, 1000)
  catch
    :exit, {:timeout, _} ->
      {:error, :timeout}
    :exit, {:noproc, _} ->
      {:error, :not_running}
  end

  @doc """
  Gets current server statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(via_tuple(), :get_stats)
  catch
    :exit, {:noproc, _} ->
      %{status: :not_running}
  end

  # Server callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.init([])
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.init([])
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.init([])
    result
  """
  def init(opts) do
    Logger.info("[IPInfoServer] Starting IPInfo enrichment server", opts: opts)

    # Trap exits for graceful shutdown
    Process.flag(:trap_exit, true)

    # Initialize the cache table
    IPInfoClient.init_cache()

    state = %{
      started_at: DateTime.utc_now(),
      request_count: 0,
      error_count: 0,
      last_request_at: nil,
      config: opts
    }

    Logger.info("[IPInfoServer] IPInfo server started successfully")
    {:ok, state}
  end

  @impl true
  def handle_call({:get_company, domain, workspace_id}, _from, state) do
    Logger.debug("[IPInfoServer] Getting company data",
      domain: domain,
      workspace_id: workspace_id
    )

    # Check billing limits before making enrichment call
    case EnrichmentUsage.can_enrich?(workspace_id) do
      true ->
        # Record billing event
        billing_metadata = %{
          domain: domain,
          source: "ipinfo",
          type: "company_enrichment"
        }

        case EnrichmentUsage.record_enrichment(workspace_id, :company, billing_metadata) do
          {:ok, :recorded} ->
            # Proceed with enrichment
            result = IPInfoClient.get_company(domain)
            new_state = update_stats(state, result)
            {:reply, result, new_state}

          {:ok, :tracker_down} ->
            # Billing tracker down but allow enrichment
            Logger.warning("[IPInfoServer] Billing tracker down, allowing enrichment",
              workspace_id: workspace_id
            )
            result = IPInfoClient.get_company(domain)
            new_state = update_stats(state, result)
            {:reply, result, new_state}

          {:error, :limit_exceeded} ->
            # Reject request due to limit
            Logger.warning("[IPInfoServer] Enrichment limit exceeded",
              workspace_id: workspace_id,
              domain: domain
            )
            new_state = update_stats(state, {:error, :limit_exceeded})
            {:reply, {:error, :enrichment_limit_exceeded}, new_state}

          {:error, :billing_failed} ->
            # Allow enrichment despite billing failure
            Logger.error("[IPInfoServer] Billing failed but allowing enrichment",
              workspace_id: workspace_id
            )
            result = IPInfoClient.get_company(domain)
            new_state = update_stats(state, result)
            {:reply, result, new_state}
        end

      false ->
        # Limit already exceeded
        Logger.warning("[IPInfoServer] Cannot enrich - limit exceeded",
          workspace_id: workspace_id
        )
        new_state = update_stats(state, {:error, :limit_exceeded})
        {:reply, {:error, :enrichment_limit_exceeded}, new_state}
    end
  end

  @impl true
  def handle_call({:get_ip_info, ip_address, workspace_id}, _from, state) do
    Logger.debug("[IPInfoServer] Getting IP info",
      ip: ip_address,
      workspace_id: workspace_id
    )

    # Check billing limits before making enrichment call
    case EnrichmentUsage.can_enrich?(workspace_id) do
      true ->
        # Record billing event
        billing_metadata = %{
          ip: ip_address,
          source: "ipinfo",
          type: "ip_enrichment"
        }

        case EnrichmentUsage.record_enrichment(workspace_id, :ip_info, billing_metadata) do
          {:ok, :recorded} ->
            # Proceed with enrichment
            result = IPInfoClient.get_ip_info(ip_address)
            new_state = update_stats(state, result)
            {:reply, result, new_state}

          {:ok, :tracker_down} ->
            # Billing tracker down but allow enrichment
            Logger.warning("[IPInfoServer] Billing tracker down, allowing enrichment",
              workspace_id: workspace_id
            )
            result = IPInfoClient.get_ip_info(ip_address)
            new_state = update_stats(state, result)
            {:reply, result, new_state}

          {:error, :limit_exceeded} ->
            # Reject request due to limit
            Logger.warning("[IPInfoServer] Enrichment limit exceeded",
              workspace_id: workspace_id,
              ip: ip_address
            )
            new_state = update_stats(state, {:error, :limit_exceeded})
            {:reply, {:error, :enrichment_limit_exceeded}, new_state}

          {:error, :billing_failed} ->
            # Allow enrichment despite billing failure
            Logger.error("[IPInfoServer] Billing failed but allowing enrichment",
              workspace_id: workspace_id
            )
            result = IPInfoClient.get_ip_info(ip_address)
            new_state = update_stats(state, result)
            {:reply, result, new_state}
        end

      false ->
        # Limit already exceeded
        Logger.warning("[IPInfoServer] Cannot enrich - limit exceeded",
          workspace_id: workspace_id
        )
        new_state = update_stats(state, {:error, :limit_exceeded})
        {:reply, {:error, :enrichment_limit_exceeded}, new_state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:health_check, _from, state) do
    Logger.debug("[IPInfoServer] Health check requested")

    # Perform a simple test request to verify service is working
    # Since our mock always returns {:ok, _}, we just verify it responds
    health_status = try do
      case IPInfoClient.get_ip_info("8.8.8.8") do
        {:ok, _} -> :ok
        _ -> {:error, :unhealthy}
      end
    rescue
      error -> {:error, error}
    end

    {:reply, health_status, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      status: :running,
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      request_count: state.request_count,
      error_count: state.error_count,
      last_request_at: state.last_request_at,
      success_rate: calculate_success_rate(state)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info({:EXIT, _from, reason}, state) do
    Logger.warning("[IPInfoServer] Received EXIT signal", reason: reason)
    {:stop, reason, state}
  end

  @impl true
  @spec handle_info({atom(), term(), term()}, map() | term()) :: {:noreply, term()}
  @doc """
  Handles info from 3-element tuple and given state.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_info({:ok, 1, []}, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_info({:ok, 2, []}, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.handle_info({:ok, 3, []}, %{})
    result
  """
  def handle_info(msg, state) do
    Logger.debug("[IPInfoServer] Received unexpected message", message: msg)
    {:noreply, state}
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.terminate(arg_1, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.terminate(arg_2, %{})
    result

    iex> PrismaticHawkeye.Enrichment.IPInfoServer.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("[IPInfoServer] Terminating IPInfo server",
      reason: reason,
      stats: %{
        total_requests: state.request_count,
        total_errors: state.error_count,
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
      }
    )
    :ok
  end

  # Private functions

  defp via_tuple do
    {:via, Registry, {@registry, @process_name}}
  end

  defp update_stats(state, result) do
    {request_count, error_count} = case result do
      {:ok, _} -> {state.request_count + 1, state.error_count}
      {:error, _} -> {state.request_count + 1, state.error_count + 1}
    end

    %{state |
      request_count: request_count,
      error_count: error_count,
      last_request_at: DateTime.utc_now()
    }
  end

  defp calculate_success_rate(%{request_count: 0}), do: 0.0
  defp calculate_success_rate(%{request_count: total, error_count: errors}) do
    success_count = total - errors
    Float.round(success_count / total * 100, 2)
  end
end