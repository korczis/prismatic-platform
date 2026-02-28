defmodule PrismaticTrinityNexus.OSINTEngine.SourceWorker do
  @moduledoc """
  Individual source worker for executing OSINT queries.

  Each worker handles:
  - Rate limiting compliance for its source
  - Query execution with retry logic
  - Result streaming to investigation channels
  - Error handling and reporting
  """

  use GenServer
  require Logger

  alias PrismaticTrinityNexus.{Investigation, OSINTEngine}

  @query_timeout 30_000
  @max_retries 3
  @retry_delay 1_000

  def start(investigation_id, source_name) do
    GenServer.start(__MODULE__, {investigation_id, source_name})
  end

  def start_link({investigation_id, source_name}) do
    GenServer.start_link(__MODULE__, {investigation_id, source_name})
  end

  @impl true
  def init({investigation_id, source_name}) do
    # Register this worker
    Registry.register(
      OSINTEngine.SourceRegistry,
      {investigation_id, source_name},
      self()
    )

    state = %{
      investigation_id: investigation_id,
      source_name: source_name,
      status: :pending,
      results: [],
      retries: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Start processing immediately
    send(self(), :start_query)

    {:ok, state}
  end

  @impl true
  def handle_info(:start_query, state) do
    new_state = %{state | status: :active}
    send(self(), :execute_query)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:execute_query, state) do
    case check_rate_limit(state.source_name) do
      :ok ->
        execute_source_query(state)

      {:wait, wait_time_ms} ->
        Logger.debug("Rate limited for #{state.source_name}, waiting #{wait_time_ms}ms")
        Process.send_after(self(), :execute_query, wait_time_ms)
        {:noreply, %{state | status: :rate_limited}}
    end
  end

  @impl true
  def handle_info({:query_result, result}, state) do
    # Process successful result
    broadcast_result(state.investigation_id, state.source_name, result)

    new_results = [result | state.results]
    new_state = %{state | results: new_results, status: :completed}

    # Notify completion
    send(PrismaticTrinityNexus.OSINTEngine, {
      :source_completed,
      state.investigation_id,
      state.source_name
    })

    {:stop, :normal, new_state}
  end

  @impl true
  def handle_info({:query_error, error}, state) do
    Logger.warning("OSINT source #{state.source_name} failed: #{inspect(error)}")

    if state.retries < @max_retries do
      # Retry with exponential backoff
      retry_delay = @retry_delay * :math.pow(2, state.retries)
      Process.send_after(self(), :execute_query, round(retry_delay))
      {:noreply, %{state | retries: state.retries + 1}}
    else
      # Max retries exceeded, mark as failed
      send(PrismaticTrinityNexus.OSINTEngine, {
        :source_failed,
        state.investigation_id,
        state.source_name,
        error
      })

      {:stop, :normal, %{state | status: :failed}}
    end
  end

  # Private helper functions

  defp execute_source_query(state) do
    # Spawn async task to execute the query
    task = Task.async(fn ->
      query_source(state.investigation_id, state.source_name)
    end)

    # Wait for result with timeout
    try do
      result = Task.await(task, @query_timeout)
      send(self(), {:query_result, result})
    catch
      :exit, reason ->
        Logger.error("Query timeout for #{state.source_name}: #{inspect(reason)}")
        send(self(), {:query_error, :timeout})
    end

    {:noreply, state}
  end

  defp query_source(investigation_id, source_name) do
    # Get investigation target
    investigation = Investigation.get!(investigation_id)
    target = investigation.target

    # Delegate to appropriate source adapter
    case source_name do
      "whois" -> query_whois(target)
      "dns_records" -> query_dns(target)
      "haveibeenpwned" -> query_hibp(target)
      "ares_cz" -> query_ares(target)
      source -> query_generic_source(source, target)
    end
  end

  defp query_whois(domain) do
    # Mock implementation - in real version, this would call actual WHOIS API
    %{
      source: "whois",
      domain: domain,
      registrar: "Example Registrar",
      created: "2020-01-01",
      expires: "2025-01-01",
      nameservers: ["ns1.example.com", "ns2.example.com"],
      contacts: %{
        registrant: %{name: "John Doe", email: "john@example.com"}
      }
    }
  end

  defp query_dns(domain) do
    # Mock implementation
    %{
      source: "dns_records",
      domain: domain,
      a_records: ["192.0.2.1"],
      mx_records: ["mail.example.com"],
      txt_records: ["v=spf1 include:_spf.example.com ~all"],
      cname_records: %{"www" => domain}
    }
  end

  defp query_hibp(email) do
    # Mock implementation
    %{
      source: "haveibeenpwned",
      email: email,
      breaches: [
        %{name: "Adobe", date: "2013-10-04", compromised_accounts: 152_000_000},
        %{name: "LinkedIn", date: "2016-05-17", compromised_accounts: 164_000_000}
      ],
      paste_count: 0
    }
  end

  defp query_ares(ico) do
    # Mock implementation for Czech business registry
    %{
      source: "ares_cz",
      ico: ico,
      name: "Example s.r.o.",
      address: "Praha 1, 110 00",
      legal_form: "Společnost s ručením omezeným",
      founded: "2018-03-15",
      active: true
    }
  end

  defp query_generic_source(source, target) do
    # Generic mock response
    %{
      source: source,
      target: target,
      data: %{message: "Mock data for #{source}"},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec check_rate_limit(String.t()) :: :ok | {:wait, pos_integer()}
  defp check_rate_limit(source_name) do
    # Check rate limit using ExRated for per-source throttling
    # Default: 10 requests per 10 seconds
    {limit, scale_ms} = rate_limit_config(source_name)

    case ExRated.check_rate("osint:#{source_name}", scale_ms, limit) do
      {:ok, _count} -> :ok
      {:error, _limit} -> {:wait, div(scale_ms, 2)}
    end
  end

  defp rate_limit_config(source_name) do
    case source_name do
      # HaveIBeenPwned: 1 request every 1.5 seconds
      "haveibeenpwned" -> {1, 1_500}
      # ARES: generous limits
      "ares_cz" -> {10, 10_000}
      # Default: 10 per 10 seconds
      _ -> {10, 10_000}
    end
  end

  defp broadcast_result(investigation_id, source_name, result) do
    send(PrismaticTrinityNexus.OSINTEngine, {
      :source_result,
      investigation_id,
      source_name,
      result
    })
  end
end