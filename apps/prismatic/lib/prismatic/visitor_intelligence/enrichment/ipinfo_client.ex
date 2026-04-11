defmodule Prismatic.VisitorIntelligence.Enrichment.IpinfoClient do
  @moduledoc """
  IPInfo enrichment client GenServer.

  Provides IP address enrichment using the IPInfo.io API service.
  Manages rate limiting, caching, and error handling for reliable enrichment.

  ## Features
  - Built-in rate limiting (1000 requests/day free tier)
  - In-memory caching with TTL
  - Automatic retries with exponential backoff
  - Database persistence of enrichment results

  ## Usage

      # Start the client (normally done by supervisor)
      {:ok, pid} = IpinfoClient.start_link([])

      # Enrich an IP address
      {:ok, data} = IpinfoClient.enrich_ip("8.8.8.8")
      # => %{
      #      city: "Mountain View",
      #      region: "California",
      #      country: "US",
      #      location: "37.3861,-122.0839",
      #      org: "AS15169 Google LLC",
      #      postal: "94035",
      #      timezone: "America/Los_Angeles"
      #    }
  """

  use GenServer
  require Logger

  alias Prismatic.Repo
  alias Prismatic.VisitorIntelligence.Schemas.IpEnrichment
  # Reserved for future billing integration
  # alias Hawkeye.Billing.{EntitlementEnforcer, EnrichmentUsage}

  @base_url "https://ipinfo.io"
  @timeout 5_000
  # 1 hour
  @cache_ttl_seconds 3_600
  @max_retries 3
  # Free tier limit
  @rate_limit_per_day 1_000

  # Client API

  @doc """
  Starts the IPInfo client GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enriches an IP address with geolocation and organization data.

  Returns cached data if available and fresh, otherwise makes an API call.
  Results are automatically persisted to the database.

  ## Parameters
  - ip_address: The IP address to enrich
  - workspace_id: Optional workspace ID for entitlement checking

  ## Returns
  - {:ok, enrichment_data} on success
  - {:error, {:entitlement_denied, details}} if entitlements check fails
  - {:error, reason} for other failures
  """
  @spec enrich_ip(String.t(), String.t() | nil) :: {:ok, map()} | {:error, term()}
  def enrich_ip(ip_address, workspace_id \\ nil) when is_binary(ip_address) do
    GenServer.call(__MODULE__, {:enrich_ip, ip_address, workspace_id}, 10_000)
  end

  @doc """
  Gets the current rate limit status.
  """
  def get_rate_limit_status do
    GenServer.call(__MODULE__, :get_rate_limit_status, 15_000)
  end

  @doc """
  Clears the in-memory cache.
  """
  def clear_cache do
    GenServer.cast(__MODULE__, :clear_cache)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Get API token from config
    api_token = Application.get_env(:prismatic_visitor_intelligence, :ipinfo)[:api_key]

    if is_nil(api_token) do
      Logger.debug(
        "IPInfo API token not configured. Using free tier (limited to 1000 requests/day)"
      )
    end

    state = %{
      api_token: api_token,
      cache: %{},
      rate_limit: %{
        requests_today: 0,
        reset_at: tomorrow_start(),
        limit: @rate_limit_per_day
      },
      stats: %{
        hits: 0,
        misses: 0,
        errors: 0,
        api_calls: 0
      }
    }

    # Schedule rate limit reset
    schedule_rate_limit_reset(state.rate_limit.reset_at)

    Logger.info("IPInfo client started. Rate limit: #{@rate_limit_per_day}/day")

    {:ok, state}
  end

  @impl true
  def handle_call({:enrich_ip, ip_address}, from, state) do
    handle_call({:enrich_ip, ip_address, nil}, from, state)
  end

  @impl true
  def handle_call({:enrich_ip, ip_address, workspace_id}, _from, state) do
    # Check cache first
    case get_from_cache(state.cache, ip_address) do
      {:ok, data} ->
        # Cache hit
        new_stats = Map.update!(state.stats, :hits, &(&1 + 1))
        {:reply, {:ok, data}, %{state | stats: new_stats}}

      :not_found ->
        # Cache miss - check database
        case get_from_database(ip_address) do
          {:ok, data} ->
            # Found in database, update cache
            new_cache = put_in_cache(state.cache, ip_address, data)
            new_stats = Map.update!(state.stats, :hits, &(&1 + 1))
            {:reply, {:ok, data}, %{state | cache: new_cache, stats: new_stats}}

          :not_found ->
            # Not in database - make API call with entitlement check
            handle_api_enrichment(ip_address, workspace_id, state)
        end
    end
  end

  @impl true
  def handle_call(:get_rate_limit_status, _from, state) do
    status = %{
      requests_used: state.rate_limit.requests_today,
      requests_remaining: state.rate_limit.limit - state.rate_limit.requests_today,
      limit: state.rate_limit.limit,
      resets_at: state.rate_limit.reset_at,
      stats: state.stats
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:clear_cache, state) do
    Logger.info("Clearing IPInfo cache")
    {:noreply, %{state | cache: %{}}}
  end

  @impl true
  def handle_info(:reset_rate_limit, state) do
    Logger.info("Resetting IPInfo rate limit counter")

    new_rate_limit = %{
      requests_today: 0,
      reset_at: tomorrow_start(),
      limit: state.rate_limit.limit
    }

    # Schedule next reset
    schedule_rate_limit_reset(new_rate_limit.reset_at)

    {:noreply, %{state | rate_limit: new_rate_limit}}
  end

  # Private Functions

  defp handle_api_enrichment(ip_address, workspace_id, state) do
    # Check entitlements first if workspace_id provided
    with :ok <- check_entitlements(workspace_id),
         :ok <- check_rate_limit(state) do
      # Make API call
      case fetch_from_api(ip_address, state.api_token) do
        {:ok, data} ->
          # Track usage for billing if workspace_id provided
          if workspace_id do
            track_enrichment_usage(workspace_id, :ip_info)
          end

          # Persist to database
          persist_to_database(ip_address, data)

          # Update cache
          new_cache = put_in_cache(state.cache, ip_address, data)

          # Update stats and rate limit
          new_stats =
            state.stats
            |> Map.update!(:misses, &(&1 + 1))
            |> Map.update!(:api_calls, &(&1 + 1))

          new_rate_limit = Map.update!(state.rate_limit, :requests_today, &(&1 + 1))

          {:reply, {:ok, data},
           %{state | cache: new_cache, stats: new_stats, rate_limit: new_rate_limit}}

        {:error, reason} = error ->
          Logger.error("IPInfo API error for #{ip_address}: #{inspect(reason)}")
          new_stats = Map.update!(state.stats, :errors, &(&1 + 1))
          {:reply, error, %{state | stats: new_stats}}
      end
    else
      {:error, :entitlement_denied, details} ->
        Logger.warning("IPInfo enrichment denied - entitlement check failed",
          workspace_id: workspace_id,
          details: details
        )

        {:reply, {:error, {:entitlement_denied, details}}, state}

      {:error, :rate_limit_exceeded} ->
        Logger.warning(
          "IPInfo rate limit exceeded. #{state.rate_limit.requests_today}/#{state.rate_limit.limit}"
        )

        {:reply, {:error, :rate_limit_exceeded}, state}
    end
  end

  defp check_entitlements(nil), do: :ok

  defp check_entitlements(workspace_id) do
    case Hawkeye.Billing.EntitlementEnforcer.check_enrichment_entitlement(workspace_id, :ip_info) do
      :allowed ->
        :ok

      {:denied, reason, http_status} ->
        {:error, :entitlement_denied, %{reason: reason, status: http_status}}
    end
  end

  defp check_rate_limit(state) do
    if state.rate_limit.requests_today >= state.rate_limit.limit do
      {:error, :rate_limit_exceeded}
    else
      :ok
    end
  end

  defp track_enrichment_usage(workspace_id, enrichment_type) do
    # Track usage for billing
    Hawkeye.Billing.EnrichmentUsage.track_usage(workspace_id, enrichment_type, 1)
  rescue
    e ->
      Logger.error("Failed to track enrichment usage",
        error: inspect(e),
        workspace_id: workspace_id,
        enrichment_type: enrichment_type
      )
  end

  defp fetch_from_api(ip_address, api_token, retry_count \\ 0) do
    url = build_url(ip_address, api_token)

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "Prismatic-Hawkeye/1.0"}
    ]

    case HTTPoison.get(url, headers, timeout: @timeout, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        parse_response(body)

      {:ok, %HTTPoison.Response{status_code: 429}} ->
        {:error, :rate_limited}

      {:ok, %HTTPoison.Response{status_code: status_code}}
      when status_code in [500, 502, 503, 504] ->
        # Server error - retry with backoff
        if retry_count < @max_retries do
          backoff = :math.pow(2, retry_count) * 1_000

          receive do
          after
            trunc(backoff) -> :ok
          end

          fetch_from_api(ip_address, api_token, retry_count + 1)
        else
          {:error, {:server_error, status_code}}
        end

      {:ok, %HTTPoison.Response{status_code: status_code, body: body}} ->
        Logger.warning("IPInfo API returned #{status_code}: #{body}")
        {:error, {:api_error, status_code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        if retry_count < @max_retries do
          backoff = :math.pow(2, retry_count) * 1_000

          receive do
          after
            trunc(backoff) -> :ok
          end

          fetch_from_api(ip_address, api_token, retry_count + 1)
        else
          {:error, {:http_error, reason}}
        end
    end
  end

  defp build_url(ip_address, nil) do
    "#{@base_url}/#{ip_address}/json"
  end

  defp build_url(ip_address, api_token) do
    "#{@base_url}/#{ip_address}?token=#{api_token}"
  end

  defp parse_response(body) do
    case Jason.decode(body) do
      {:ok, data} ->
        # Transform to our standard format
        enrichment = %{
          ip: data["ip"],
          city: data["city"],
          region: data["region"],
          country: data["country"],
          country_name: get_country_name(data["country"]),
          location: data["loc"],
          latitude: parse_latitude(data["loc"]),
          longitude: parse_longitude(data["loc"]),
          org: data["org"],
          asn: parse_asn(data["org"]),
          postal: data["postal"],
          timezone: data["timezone"],
          hostname: data["hostname"],
          bogon: data["bogon"] || false,
          raw_response: data
        }

        {:ok, enrichment}

      {:error, _} = error ->
        error
    end
  end

  defp parse_latitude(nil), do: nil

  defp parse_latitude(loc) do
    case String.split(loc, ",") do
      [lat, _lng] -> String.to_float(lat)
      _ -> nil
    end
  end

  defp parse_longitude(nil), do: nil

  defp parse_longitude(loc) do
    case String.split(loc, ",") do
      [_lat, lng] -> String.to_float(lng)
      _ -> nil
    end
  end

  defp parse_asn(nil), do: nil

  defp parse_asn(org) do
    case Regex.run(~r/AS(\d+)/, org) do
      [_, asn] -> "AS#{asn}"
      _ -> nil
    end
  end

  defp get_country_name(code) do
    # Simple country code to name mapping (extend as needed)
    country_names = %{
      "US" => "United States",
      "GB" => "United Kingdom",
      "DE" => "Germany",
      "FR" => "France",
      "JP" => "Japan",
      "CN" => "China",
      "CA" => "Canada",
      "AU" => "Australia",
      "CZ" => "Czech Republic",
      "SK" => "Slovakia"
      # Add more as needed
    }

    Map.get(country_names, code, code)
  end

  defp get_from_cache(cache, ip_address) do
    case Map.get(cache, ip_address) do
      nil ->
        :not_found

      %{data: data, expires_at: expires_at} ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, data}
        else
          :not_found
        end
    end
  end

  defp put_in_cache(cache, ip_address, data) do
    expires_at = DateTime.add(DateTime.utc_now(), @cache_ttl_seconds, :second)

    Map.put(cache, ip_address, %{
      data: data,
      expires_at: expires_at
    })
  end

  defp get_from_database(ip_address) do
    # Check if we have recent enrichment data
    cutoff = DateTime.add(DateTime.utc_now(), -@cache_ttl_seconds, :second)

    case Repo.get_by(IpEnrichment, ip_address: ip_address) do
      nil ->
        :not_found

      %IpEnrichment{updated_at: updated_at} = enrichment when updated_at > cutoff ->
        {:ok, enrichment_to_map(enrichment)}

      _ ->
        # Data too old
        :not_found
    end
  end

  defp persist_to_database(ip_address, data) do
    attrs = %{
      ip_address: ip_address,
      city: Map.get(data, :city),
      region: Map.get(data, :region),
      country: Map.get(data, :country),
      country_name: Map.get(data, :country_name),
      latitude: Map.get(data, :latitude),
      longitude: Map.get(data, :longitude),
      org: Map.get(data, :org),
      asn: Map.get(data, :asn),
      postal: Map.get(data, :postal),
      timezone: Map.get(data, :timezone),
      hostname: Map.get(data, :hostname),
      bogon: Map.get(data, :bogon),
      raw_response: Map.get(data, :raw_response),
      provider: "ipinfo"
    }

    case Repo.get_by(IpEnrichment, ip_address: ip_address) do
      nil ->
        %IpEnrichment{}
        |> IpEnrichment.changeset(attrs)
        |> Repo.insert()

      existing ->
        existing
        |> IpEnrichment.changeset(attrs)
        |> Repo.update()
    end
  end

  defp enrichment_to_map(enrichment) do
    %{
      ip: enrichment.ip_address,
      city: enrichment.city,
      region: enrichment.region,
      country: enrichment.country,
      country_name: enrichment.country_name,
      location: format_location(enrichment.latitude, enrichment.longitude),
      latitude: enrichment.latitude,
      longitude: enrichment.longitude,
      org: enrichment.org,
      asn: enrichment.asn,
      postal: enrichment.postal,
      timezone: enrichment.timezone,
      hostname: enrichment.hostname,
      bogon: enrichment.bogon,
      raw_response: enrichment.raw_response
    }
  end

  defp format_location(nil, nil), do: nil
  defp format_location(lat, lng), do: "#{lat},#{lng}"

  defp tomorrow_start do
    DateTime.utc_now()
    |> DateTime.to_date()
    |> Date.add(1)
    |> DateTime.new!(~T[00:00:00], "Etc/UTC")
  end

  defp schedule_rate_limit_reset(reset_at) do
    delay = DateTime.diff(reset_at, DateTime.utc_now(), :millisecond)

    if delay > 0 do
      Process.send_after(self(), :reset_rate_limit, delay)
    else
      # Already past reset time, reset immediately
      Process.send_after(self(), :reset_rate_limit, 0)
    end
  end
end
