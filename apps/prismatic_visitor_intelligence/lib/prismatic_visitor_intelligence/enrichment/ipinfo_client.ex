defmodule PrismaticVisitorIntelligence.Enrichment.IPInfoClient do
  @moduledoc """
  IPinfo.io API client with intelligent caching and rate limiting.

  ## Features

  - Production-grade IPinfo.io API integration
  - Multi-layer caching (ETS + Redis)
  - Automatic rate limiting (50k/month free tier)
  - Company identification and enrichment
  - VPN/proxy/threat detection
  - ASN and carrier information
  - Privacy-compliant data handling

  ## Configuration

      config :prismatic_visitor_intelligence, :ipinfo,
        api_key: System.get_env("IPINFO_API_KEY"),
        cache_ttl: :timer.hours(24),
        rate_limit: 50_000,  # Monthly limit for free tier
        timeout: 5_000

  ## Usage

      # Basic lookup
      {:ok, data} = IPInfoClient.lookup("8.8.8.8")

      # Company identification
      {:ok, company} = IPInfoClient.get_company("203.0.113.42")

      # Batch lookup with caching
      {:ok, results} = IPInfoClient.batch_lookup(["8.8.8.8", "1.1.1.1"])
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :ipinfo_cache
  @cache_ttl :timer.hours(24)
  @batch_size 100
  @timeout 5_000
  @base_url "https://ipinfo.io"

  # Rate limiting (free tier: 50k/month = ~1,600/day = ~67/hour)
  @monthly_limit 50_000
  @daily_limit 1_600
  @hourly_limit 67

  defstruct [
    :api_key,
    :rate_tracker,
    :metrics,
    :cache_stats
  ]

  @type ip_info :: %{
          ip: String.t(),
          hostname: String.t() | nil,
          city: String.t() | nil,
          region: String.t() | nil,
          country: String.t() | nil,
          loc: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          org: String.t() | nil,
          postal: String.t() | nil,
          timezone: String.t() | nil,
          asn: map() | nil,
          company: map() | nil,
          carrier: map() | nil,
          privacy: map() | nil,
          abuse: map() | nil,
          domains: map() | nil,
          enriched_at: DateTime.t()
        }

  @type company_info :: %{
          name: String.t(),
          domain: String.t() | nil,
          type: String.t() | nil,
          asn: String.t() | nil,
          network: String.t() | nil
        }

  # ========== Client API ==========

  @doc """
  Starts the IPinfo.io client.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Lookup detailed IP information with caching.

  ## Examples

      {:ok, info} = IPInfoClient.lookup("8.8.8.8")
      %{
        ip: "8.8.8.8",
        hostname: "dns.google",
        city: "Mountain View",
        region: "California",
        country: "US",
        org: "AS15169 Google LLC",
        company: %{name: "Google LLC", domain: "google.com", type: "hosting"}
      }
  """
  @spec lookup(String.t(), keyword()) :: {:ok, ip_info()} | {:error, term()}
  def lookup(ip_address, opts \\ []) when is_binary(ip_address) do
    cache_key = build_cache_key(ip_address, opts)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup, ip_address, opts}, @timeout * 2)
    end
  end

  @doc """
  Batch lookup multiple IPs efficiently.
  Uses pipelining and intelligent caching.
  """
  @spec batch_lookup([String.t()], keyword()) :: {:ok, map()} | {:error, term()}
  def batch_lookup(ip_addresses, opts \\ []) when is_list(ip_addresses) do
    GenServer.call(__MODULE__, {:batch_lookup, ip_addresses, opts}, @timeout * 5)
  end

  @doc """
  Get company information from an IP address.
  """
  @spec get_company(String.t()) :: {:ok, company_info()} | {:error, term()}
  def get_company(ip_address) when is_binary(ip_address) do
    case lookup(ip_address, fields: ["org", "asn", "company", "privacy"]) do
      {:ok, data} ->
        {:ok, extract_company_info(data)}

      error ->
        error
    end
  end

  @doc """
  Check if an IP belongs to a known company.
  """
  @spec is_company_ip?(String.t()) :: boolean()
  def is_company_ip?(ip_address) do
    case get_company(ip_address) do
      {:ok, %{type: type}} when type in ["business", "enterprise", "education"] ->
        true

      _ ->
        false
    end
  end

  @doc """
  Check if IP is a threat (VPN/proxy/Tor).
  """
  @spec is_threat?(String.t()) :: boolean()
  def is_threat?(ip_address) do
    case lookup(ip_address, fields: ["privacy"]) do
      {:ok, %{privacy: privacy}} when is_map(privacy) ->
        privacy["vpn"] == true or
          privacy["proxy"] == true or
          privacy["tor"] == true or
          privacy["relay"] == true

      _ ->
        false
    end
  end

  @doc """
  Get geolocation data for an IP.
  """
  @spec get_geolocation(String.t()) :: {:ok, map()} | {:error, term()}
  def get_geolocation(ip_address) do
    case lookup(ip_address, fields: ["city", "region", "country", "loc", "postal", "timezone"]) do
      {:ok, data} ->
        {lat, lon} = parse_location(data[:loc])

        {:ok, %{
          city: data[:city],
          region: data[:region],
          country: data[:country],
          postal: data[:postal],
          timezone: data[:timezone],
          latitude: lat,
          longitude: lon
        }}

      error ->
        error
    end
  end

  @doc """
  Get current rate limit status.
  """
  @spec rate_limit_status() :: map()
  def rate_limit_status do
    GenServer.call(__MODULE__, :rate_limit_status)
  end

  @doc """
  Get cache statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    GenServer.call(__MODULE__, :cache_stats)
  end

  @doc """
  Clear the cache (admin function).
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    GenServer.call(__MODULE__, :clear_cache)
  end

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    api_key = opts[:api_key] || get_api_key()

    Logger.info("[IPInfoClient] Starting with #{if api_key, do: "API key", else: "no API key (free tier)"}")

    # Initialize rate tracking
    rate_tracker = %{
      hourly: %{count: 0, reset_at: next_hour()},
      daily: %{count: 0, reset_at: next_day()},
      monthly: %{count: 0, reset_at: next_month()}
    }

    # Initialize metrics
    metrics = %{
      total_lookups: 0,
      cache_hits: 0,
      cache_misses: 0,
      api_calls: 0,
      api_errors: 0,
      rate_limited: 0
    }

    state = %__MODULE__{
      api_key: api_key,
      rate_tracker: rate_tracker,
      metrics: metrics,
      cache_stats: %{size: 0, oldest: nil, newest: nil}
    }

    # Schedule rate limit resets
    schedule_rate_resets()

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, ip_address, opts}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_lookup(ip_address, opts, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:batch_lookup, ip_addresses, opts}, _from, state) do
    # Check cache first
    cached_results = Enum.reduce(ip_addresses, %{}, fn ip, acc ->
      cache_key = build_cache_key(ip, opts)
      case get_from_cache(cache_key) do
        {:ok, cached} -> Map.put(acc, ip, cached)
        _ -> acc
      end
    end)

    # Find IPs that need API calls
    missing_ips = ip_addresses -- Map.keys(cached_results)

    if Enum.empty?(missing_ips) do
      {:reply, {:ok, cached_results}, state}
    else
      case check_rate_limits(state, length(missing_ips)) do
        {:ok, state} ->
          perform_batch_lookup(missing_ips, cached_results, opts, state)

        {:error, :rate_limited} = error ->
          new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
          {:reply, error, %{state | metrics: new_metrics}}
      end
    end
  end

  @impl true
  def handle_call(:rate_limit_status, _from, state) do
    status = %{
      hourly: %{
        used: state.rate_tracker.hourly.count,
        limit: @hourly_limit,
        reset_at: state.rate_tracker.hourly.reset_at
      },
      daily: %{
        used: state.rate_tracker.daily.count,
        limit: @daily_limit,
        reset_at: state.rate_tracker.daily.reset_at
      },
      monthly: %{
        used: state.rate_tracker.monthly.count,
        limit: @monthly_limit,
        reset_at: state.rate_tracker.monthly.reset_at
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:cache_stats, _from, state) do
    stats = Map.merge(state.cache_stats, %{
      hit_rate: calculate_hit_rate(state.metrics)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear_cache, _from, state) do
    # Clear all entries from the cache table
    :ets.delete_all_objects(@cache_table)
    new_cache_stats = %{size: 0, oldest: nil, newest: nil}

    {:reply, :ok, %{state | cache_stats: new_cache_stats}}
  end

  @impl true
  def handle_info(:reset_hourly, state) do
    new_tracker = put_in(state.rate_tracker.hourly, %{count: 0, reset_at: next_hour()})
    Process.send_after(self(), :reset_hourly, :timer.hours(1))

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  @impl true
  def handle_info(:reset_daily, state) do
    new_tracker = put_in(state.rate_tracker.daily, %{count: 0, reset_at: next_day()})
    Process.send_after(self(), :reset_daily, :timer.hours(24))

    Logger.info("[IPInfoClient] Daily rate limit reset. Yesterday's usage: #{state.rate_tracker.daily.count}/#{@daily_limit}")

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  @impl true
  def handle_info(:reset_monthly, state) do
    new_tracker = put_in(state.rate_tracker.monthly, %{count: 0, reset_at: next_month()})

    # Calculate next monthly reset
    days_in_month = Date.days_in_month(Date.utc_today())
    Process.send_after(self(), :reset_monthly, :timer.hours(24 * days_in_month))

    Logger.info("[IPInfoClient] Monthly rate limit reset. Last month's usage: #{state.rate_tracker.monthly.count}/#{@monthly_limit}")

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  # ========== Private Functions ==========

  defp perform_lookup(ip_address, opts, state) do
    cache_key = build_cache_key(ip_address, opts)

    case make_api_request(ip_address, opts, state.api_key) do
      {:ok, data} ->
        enriched_data = Map.put(data, :enriched_at, DateTime.utc_now())

        # Cache the result
        Cache.put(@cache_table, cache_key, enriched_data, ttl: @cache_ttl)

        # Update metrics and rate tracking
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)
          |> update_cache_stats(cache_key)

        {:reply, {:ok, enriched_data}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[IPInfoClient] API request failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_batch_lookup(ip_addresses, cached_results, opts, state) do
    # Process in batches to avoid overwhelming the API
    chunks = Enum.chunk_every(ip_addresses, @batch_size)

    {all_results, final_state} = Enum.reduce(chunks, {cached_results, state}, fn chunk, {acc_results, acc_state} ->
      # Make parallel requests for the batch
      tasks = Enum.map(chunk, fn ip ->
        Task.async(fn ->
          case make_api_request(ip, opts, acc_state.api_key) do
            {:ok, data} -> {ip, Map.put(data, :enriched_at, DateTime.utc_now())}
            {:error, _} -> {ip, nil}
          end
        end)
      end)

      # Collect results with timeout
      batch_results = Task.await_many(tasks, @timeout)

      # Update results and cache
      valid_results = Enum.reduce(batch_results, acc_results, fn
        {ip, data}, acc when not is_nil(data) ->
          cache_key = build_cache_key(ip, opts)
          Cache.put(@cache_table, cache_key, data, ttl: @cache_ttl)
          Map.put(acc, ip, data)

        _, acc ->
          acc
      end)

      # Update state
      successful_count = Enum.count(batch_results, fn {_, data} -> not is_nil(data) end)
      new_state = acc_state
        |> update_rate_tracker(successful_count)
        |> update_metrics(:api_calls, successful_count)

      {valid_results, new_state}
    end)

    {:reply, {:ok, all_results}, final_state}
  end

  defp make_api_request(ip_address, opts, api_key) do
    # Build URL with optional fields
    fields = opts[:fields] || ["city", "region", "country", "org", "loc", "postal", "timezone", "asn"]
    field_params = if fields, do: "?" <> URI.encode_query(%{fields: Enum.join(fields, ",")}), else: ""

    url = "#{@base_url}/#{ip_address}#{field_params}"

    headers = if api_key do
      [{"Authorization", "Bearer #{api_key}"}]
    else
      []
    end

    case Req.get(url, headers: headers, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, parse_ipinfo_response(body)}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("[IPInfoClient] Request failed: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp parse_ipinfo_response(body) do
    # Parse location if present
    {lat, lon} = if body["loc"], do: parse_location(body["loc"]), else: {nil, nil}

    %{
      ip: body["ip"],
      hostname: body["hostname"],
      city: body["city"],
      region: body["region"],
      country: body["country"],
      loc: body["loc"],
      latitude: lat,
      longitude: lon,
      org: body["org"],
      postal: body["postal"],
      timezone: body["timezone"],
      asn: body["asn"],
      company: body["company"],
      carrier: body["carrier"],
      privacy: body["privacy"],
      abuse: body["abuse"],
      domains: body["domains"]
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_company_info(data) do
    # Extract company information from various fields
    company_name = case data do
      %{company: %{"name" => name}} -> name
      %{org: org} when is_binary(org) -> extract_org_name(org)
      _ -> nil
    end

    %{
      name: company_name,
      domain: get_in(data, [:company, "domain"]),
      type: determine_company_type(data),
      asn: get_in(data, [:asn, "asn"]),
      network: get_in(data, [:asn, "name"])
    }
  end

  defp extract_org_name(org_string) do
    # Extract organization name from "AS12345 Company Name" format
    case Regex.run(~r/^AS\d+\s+(.+)$/, org_string) do
      [_, name] -> String.trim(name)
      _ -> org_string
    end
  end

  defp determine_company_type(data) do
    cond do
      get_in(data, [:company, "type"]) -> get_in(data, [:company, "type"])
      get_in(data, [:privacy, "hosting"]) == true -> "hosting"
      get_in(data, [:privacy, "vpn"]) == true -> "vpn"
      get_in(data, [:asn, "type"]) == "business" -> "business"
      get_in(data, [:asn, "type"]) == "education" -> "education"
      true -> "isp"
    end
  end

  defp parse_location(nil), do: {nil, nil}
  defp parse_location(loc_string) when is_binary(loc_string) do
    case String.split(loc_string, ",") do
      [lat_str, lon_str] ->
        {String.to_float(lat_str), String.to_float(lon_str)}
      _ ->
        {nil, nil}
    end
  end
  defp parse_location(_), do: {nil, nil}

  defp build_cache_key(ip_address, opts) do
    fields = opts[:fields] || []
    field_hash = :erlang.phash2(fields)
    "ipinfo:#{ip_address}:#{field_hash}"
  end

  defp get_from_cache(cache_key) do
    Cache.get(@cache_table, cache_key)
  end

  defp record_cache_hit do
    :telemetry.execute(
      [:ipinfo_client, :cache, :hit],
      %{count: 1},
      %{}
    )
  end

  defp check_rate_limits(state, count \\ 1) do
    hourly_ok = state.rate_tracker.hourly.count + count <= @hourly_limit
    daily_ok = state.rate_tracker.daily.count + count <= @daily_limit
    monthly_ok = state.rate_tracker.monthly.count + count <= @monthly_limit

    if hourly_ok and daily_ok and monthly_ok do
      {:ok, state}
    else
      Logger.warning("[IPInfoClient] Rate limit exceeded - H: #{state.rate_tracker.hourly.count}/#{@hourly_limit}, D: #{state.rate_tracker.daily.count}/#{@daily_limit}, M: #{state.rate_tracker.monthly.count}/#{@monthly_limit}")
      {:error, :rate_limited}
    end
  end

  defp update_rate_tracker(state, count) do
    new_tracker = state.rate_tracker
      |> update_in([:hourly, :count], &(&1 + count))
      |> update_in([:daily, :count], &(&1 + count))
      |> update_in([:monthly, :count], &(&1 + count))

    %{state | rate_tracker: new_tracker}
  end

  defp update_metrics(state, key, count) do
    new_metrics = Map.update!(state.metrics, key, &(&1 + count))
    %{state | metrics: new_metrics}
  end

  defp update_cache_stats(state, cache_key) do
    now = DateTime.utc_now()

    new_stats = state.cache_stats
      |> Map.update!(:size, &(&1 + 1))
      |> Map.put(:newest, {cache_key, now})
      |> then(fn stats ->
        if is_nil(stats.oldest) do
          Map.put(stats, :oldest, {cache_key, now})
        else
          stats
        end
      end)

    %{state | cache_stats: new_stats}
  end

  defp calculate_hit_rate(%{cache_hits: hits, cache_misses: misses}) when hits + misses > 0 do
    Float.round(hits / (hits + misses) * 100, 2)
  end
  defp calculate_hit_rate(_), do: 0.0

  defp schedule_rate_resets do
    # Schedule hourly reset
    Process.send_after(self(), :reset_hourly, time_until_next_hour())

    # Schedule daily reset
    Process.send_after(self(), :reset_daily, time_until_next_day())

    # Schedule monthly reset
    Process.send_after(self(), :reset_monthly, time_until_next_month())
  end

  defp time_until_next_hour do
    now = DateTime.utc_now()
    next = %{now | minute: 0, second: 0, microsecond: {0, 0}}
      |> DateTime.add(3600, :second)

    DateTime.diff(next, now, :millisecond)
  end

  defp time_until_next_day do
    now = DateTime.utc_now()
    tomorrow = Date.add(Date.utc_today(), 1)
    next = DateTime.new!(tomorrow, ~T[00:00:00])

    DateTime.diff(next, now, :millisecond)
  end

  defp time_until_next_month do
    today = Date.utc_today()
    next_month = if today.month == 12 do
      Date.new!(today.year + 1, 1, 1)
    else
      Date.new!(today.year, today.month + 1, 1)
    end

    next = DateTime.new!(next_month, ~T[00:00:00])
    DateTime.diff(next, DateTime.utc_now(), :millisecond)
  end

  defp next_hour do
    DateTime.utc_now()
    |> DateTime.add(3600, :second)
    |> DateTime.truncate(:second)
  end

  defp next_day do
    Date.utc_today()
    |> Date.add(1)
    |> DateTime.new!(~T[00:00:00])
  end

  defp next_month do
    today = Date.utc_today()
    if today.month == 12 do
      Date.new!(today.year + 1, 1, 1)
    else
      Date.new!(today.year, today.month + 1, 1)
    end
    |> DateTime.new!(~T[00:00:00])
  end

  defp get_api_key do
    Application.get_env(:prismatic_visitor_intelligence, :ipinfo)[:api_key] ||
      System.get_env("IPINFO_API_KEY")
  end
end