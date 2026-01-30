defmodule PrismaticPerimeter.Sandbox.NetworkIsolation do
  @moduledoc """
  Network isolation layer for PrismaticPerimeter EASM operations.

  Controls external network access through whitelists for:
  - Certificate Transparency (CT) logs
  - OSINT API providers
  - DNS resolvers

  ## Features

  - Whitelist-based access control
  - Rate limiting per host
  - Emergency lockdown capability
  - Request tracking and auditing

  ## Usage

      # Check if host is allowed
      NetworkIsolation.is_host_allowed?("crt.sh")

      # Add custom host to whitelist
      NetworkIsolation.add_to_whitelist(:osint_api, "custom-api.example.com")

      # Record a request for rate limiting
      NetworkIsolation.record_request("api.shodan.io")
  """

  use GenServer
  require Logger

  @ct_log_whitelist [
    "crt.sh",
    "ct.googleapis.com",
    "ct.cloudflare.com",
    "yeti2025.ct.digicert.com",
    "mammoth.ct.digicert.com",
    "oak.ct.letsencrypt.org",
    "ct.entrust.net",
    "ctlog.api.venafi.com",
    "ct2.digicert-ct.com"
  ]

  @osint_api_whitelist [
    "api.shodan.io",
    "internetdb.shodan.io",
    "viewdns.info",
    "api.securitytrails.com",
    "search.censys.io",
    "ipinfo.io",
    "api.greynoise.io",
    "api.abuseipdb.com",
    "otx.alienvault.com",
    "api.virustotal.com",
    "urlhaus-api.abuse.ch",
    "threatfox-api.abuse.ch",
    "api.binaryedge.io",
    "onyphe.io",
    "fullhunt.io"
  ]

  @dns_whitelist [
    "1.1.1.1",
    "1.0.0.1",
    "8.8.8.8",
    "8.8.4.4",
    "9.9.9.9",
    "149.112.112.112",
    "208.67.222.222",
    "208.67.220.220"
  ]

  @type state :: %{
          mode: atom(),
          ct_log_whitelist: list(String.t()),
          osint_api_whitelist: list(String.t()),
          dns_whitelist: list(String.t()),
          custom_whitelist: list(String.t()),
          request_counts: map(),
          lockdown: boolean(),
          rate_limit: non_neg_integer(),
          rate_window_ms: non_neg_integer()
        }

  # Client API

  @doc "Starts the NetworkIsolation GenServer"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Initializes network isolation with given options"
  @spec initialize(keyword()) :: :ok
  def initialize(opts \\ []) do
    case Process.whereis(__MODULE__) do
      nil ->
        {:ok, _pid} = start_link(opts)
        :ok

      _pid ->
        GenServer.call(__MODULE__, {:reinitialize, opts})
    end
  end

  @doc "Checks if a host is allowed by any whitelist"
  @spec is_host_allowed?(String.t()) :: boolean()
  def is_host_allowed?(host) when is_binary(host) do
    GenServer.call(__MODULE__, {:is_allowed, host})
  catch
    :exit, _ -> false
  end

  @doc "Checks if a host is an allowed CT log"
  @spec is_ct_log_allowed?(String.t()) :: boolean()
  def is_ct_log_allowed?(host) when is_binary(host) do
    GenServer.call(__MODULE__, {:is_ct_log_allowed, host})
  catch
    :exit, _ -> false
  end

  @doc "Checks if a host is an allowed OSINT API"
  @spec is_osint_api_allowed?(String.t()) :: boolean()
  def is_osint_api_allowed?(host) when is_binary(host) do
    GenServer.call(__MODULE__, {:is_osint_api_allowed, host})
  catch
    :exit, _ -> false
  end

  @doc "Adds a host to the specified whitelist category"
  @spec add_to_whitelist(atom(), String.t()) :: :ok
  def add_to_whitelist(category, host) when is_atom(category) and is_binary(host) do
    GenServer.call(__MODULE__, {:add_to_whitelist, category, host})
  end

  @doc "Records a request for rate limiting"
  @spec record_request(String.t()) :: :ok | {:error, :rate_limited}
  def record_request(host) when is_binary(host) do
    GenServer.call(__MODULE__, {:record_request, host})
  catch
    :exit, _ -> {:error, :not_running}
  end

  @doc "Sets the isolation mode"
  @spec set_mode(atom()) :: :ok
  def set_mode(mode) when mode in [:strict, :standard, :permissive] do
    GenServer.call(__MODULE__, {:set_mode, mode})
  catch
    :exit, _ -> :ok
  end

  @doc "Triggers emergency lockdown"
  @spec lockdown() :: :ok
  def lockdown do
    GenServer.call(__MODULE__, :lockdown)
  catch
    :exit, _ -> :ok
  end

  @doc "Gets current status"
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  catch
    :exit, _ -> %{mode: :strict, lockdown: true}
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    mode = Keyword.get(opts, :isolation_level, :standard)
    rate_limit = Keyword.get(opts, :rate_limit, 100)
    rate_window = Keyword.get(opts, :rate_window_ms, 60_000)

    state = %{
      mode: mode,
      ct_log_whitelist: @ct_log_whitelist,
      osint_api_whitelist: @osint_api_whitelist,
      dns_whitelist: @dns_whitelist,
      custom_whitelist: [],
      request_counts: %{},
      lockdown: false,
      rate_limit: rate_limit,
      rate_window_ms: rate_window
    }

    # Schedule periodic cleanup of rate limit counters
    Process.send_after(self(), :cleanup_counters, rate_window)

    Logger.info("[NetworkIsolation] Started with mode: #{mode}")
    {:ok, state}
  end

  @impl true
  def handle_call({:reinitialize, opts}, _from, state) do
    mode = Keyword.get(opts, :isolation_level, state.mode)
    new_state = %{state | mode: mode, lockdown: false, request_counts: %{}}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:is_allowed, host}, _from, state) do
    result = not state.lockdown and host_in_any_whitelist?(host, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:is_ct_log_allowed, host}, _from, state) do
    result = not state.lockdown and host_matches_list?(host, state.ct_log_whitelist)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:is_osint_api_allowed, host}, _from, state) do
    result = not state.lockdown and host_matches_list?(host, state.osint_api_whitelist)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:add_to_whitelist, :ct_log, host}, _from, state) do
    new_state = %{state | ct_log_whitelist: [host | state.ct_log_whitelist]}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:add_to_whitelist, :osint_api, host}, _from, state) do
    new_state = %{state | osint_api_whitelist: [host | state.osint_api_whitelist]}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:add_to_whitelist, :dns, host}, _from, state) do
    new_state = %{state | dns_whitelist: [host | state.dns_whitelist]}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:add_to_whitelist, :custom, host}, _from, state) do
    new_state = %{state | custom_whitelist: [host | state.custom_whitelist]}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:add_to_whitelist, _category, _host}, _from, state) do
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:record_request, host}, _from, state) do
    if state.lockdown do
      {:reply, {:error, :lockdown}, state}
    else
      count = Map.get(state.request_counts, host, 0) + 1

      if count > state.rate_limit do
        Logger.warning("[NetworkIsolation] Rate limit exceeded for host: #{host}")
        {:reply, {:error, :rate_limited}, state}
      else
        new_counts = Map.put(state.request_counts, host, count)
        {:reply, :ok, %{state | request_counts: new_counts}}
      end
    end
  end

  @impl true
  def handle_call({:set_mode, mode}, _from, state) do
    Logger.info("[NetworkIsolation] Mode changed to: #{mode}")
    {:reply, :ok, %{state | mode: mode}}
  end

  @impl true
  def handle_call(:lockdown, _from, state) do
    Logger.error("[NetworkIsolation] LOCKDOWN activated")
    {:reply, :ok, %{state | lockdown: true}}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      mode: state.mode,
      lockdown: state.lockdown,
      ct_log_count: length(state.ct_log_whitelist),
      osint_api_count: length(state.osint_api_whitelist),
      dns_count: length(state.dns_whitelist),
      custom_count: length(state.custom_whitelist),
      request_counts: map_size(state.request_counts)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_info(:cleanup_counters, state) do
    # Reset counters periodically
    Process.send_after(self(), :cleanup_counters, state.rate_window_ms)
    {:noreply, %{state | request_counts: %{}}}
  end

  # Private Functions

  defp host_in_any_whitelist?(host, state) do
    host_matches_list?(host, state.ct_log_whitelist) or
      host_matches_list?(host, state.osint_api_whitelist) or
      host_matches_list?(host, state.dns_whitelist) or
      host_matches_list?(host, state.custom_whitelist) or
      host in ["localhost", "127.0.0.1", "::1"]
  end

  defp host_matches_list?(host, list) do
    normalized = normalize_host(host)

    Enum.any?(list, fn allowed ->
      normalized_allowed = normalize_host(allowed)
      normalized == normalized_allowed or String.ends_with?(normalized, "." <> normalized_allowed)
    end)
  end

  defp normalize_host(host) do
    host
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/^(https?:\/\/)/, "")
    |> String.replace(~r/[\/:].*$/, "")
  end
end
