defmodule Prismatic.AutoCrawler.FetchWorker do
  @moduledoc """
  AutoCrawler Fetch Worker - Concurrent HTTP fetching with rate limiting.

  Individual worker process for fetching URLs with:
  - HTTP client with connection pooling (Finch)
  - Circuit breaker pattern for failing domains
  - Exponential backoff retry logic
  - Adaptive rate limiting per domain
  - Response validation and error handling

  Workers are supervised by FetchSupervisor and coordinate with the Planner
  to pull URLs from the frontier and report results.

  ## Usage

      # Start fetch worker (usually started by supervisor)
      {:ok, pid} = FetchWorker.start_link(worker_id: "worker-1", planner: MyPlanner)

      # Worker automatically pulls URLs from planner and fetches them
      # Results are reported back to planner via mark_completed/mark_failed

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.FetchWorker,
        request_timeout: 30_000,
        connect_timeout: 10_000,
        max_redirects: 5,
        user_agent: "PrismaticBot/1.0",
        retry_delays: [1_000, 2_000, 4_000, 8_000],
        circuit_breaker: %{
          failure_threshold: 5,
          reset_timeout: 30_000,
          half_open_max_requests: 3
        }

  """

  use GenServer

  alias PrismaticOsintSources.Http.ContentEncoding

  require Logger

  @typedoc "Worker configuration"
  @type config :: %{
          request_timeout: pos_integer(),
          connect_timeout: pos_integer(),
          max_redirects: pos_integer(),
          user_agent: String.t(),
          retry_delays: [pos_integer()],
          circuit_breaker: %{
            failure_threshold: pos_integer(),
            reset_timeout: pos_integer(),
            half_open_max_requests: pos_integer()
          }
        }

  @typedoc "Circuit breaker state"
  @type circuit_state :: :closed | :open | :half_open

  @typedoc "Circuit breaker data"
  @type circuit_breaker :: %{
          state: circuit_state(),
          failure_count: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          half_open_requests: non_neg_integer()
        }

  @typedoc "Domain rate limiting data"
  @type rate_limiter :: %{
          domain: String.t(),
          requests_this_second: non_neg_integer(),
          current_second: non_neg_integer(),
          max_requests_per_second: pos_integer(),
          last_request: DateTime.t() | nil,
          backoff_until: DateTime.t() | nil
        }

  @typedoc "Worker state"
  @type state :: %{
          worker_id: String.t(),
          planner: GenServer.server(),
          config: config(),
          circuit_breakers: %{String.t() => circuit_breaker()},
          rate_limiters: %{String.t() => rate_limiter()},
          stats: %{
            requests_made: non_neg_integer(),
            requests_successful: non_neg_integer(),
            requests_failed: non_neg_integer(),
            bytes_downloaded: non_neg_integer(),
            avg_response_time_ms: float()
          },
          current_fetch:
            %{
              url: String.t(),
              started_at: DateTime.t(),
              timeout_ref: reference()
            }
            | nil
        }

  # Default configuration
  @default_config %{
    request_timeout: 30_000,
    connect_timeout: 10_000,
    max_redirects: 5,
    user_agent: "PrismaticBot/1.0 (+https://prismatic.platform/bot)",
    retry_delays: [1_000, 2_000, 4_000, 8_000],
    circuit_breaker: %{
      failure_threshold: 5,
      reset_timeout: 30_000,
      half_open_max_requests: 3
    }
  }

  # Default rate limits per domain (requests per second)
  @default_rate_limit 2

  # Poll interval when no work available (milliseconds)
  @poll_interval 1_000

  ## Public API

  @doc """
  Start the FetchWorker GenServer.

  ## Options

    * `:worker_id` - Unique worker identifier (required)
    * `:planner` - Planner GenServer PID or name (required)
    * `:config` - Configuration overrides

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    worker_id = Keyword.fetch!(opts, :worker_id)

    GenServer.start_link(__MODULE__, opts,
      name: {:via, Registry, {Prismatic.AutoCrawler.WorkerRegistry, worker_id}}
    )
  end

  @doc """
  Get worker statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(worker) do
    GenServer.call(worker, :get_stats, 5_000)
  end

  @doc """
  Get worker status and current fetch information.
  """
  @spec get_status(GenServer.server()) :: map()
  def get_status(worker) do
    GenServer.call(worker, :get_status, 5_000)
  end

  @doc """
  Stop worker gracefully.
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(worker) do
    GenServer.stop(worker, :normal)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    worker_id = Keyword.fetch!(opts, :worker_id)
    planner = Keyword.fetch!(opts, :planner)

    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    state = %{
      worker_id: worker_id,
      planner: planner,
      config: config,
      circuit_breakers: %{},
      rate_limiters: %{},
      stats: %{
        requests_made: 0,
        requests_successful: 0,
        requests_failed: 0,
        bytes_downloaded: 0,
        avg_response_time_ms: 0.0
      },
      current_fetch: nil
    }

    Logger.info("FetchWorker #{worker_id} started")

    # Start fetch loop
    send(self(), :fetch_next)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        circuit_breakers: map_size(state.circuit_breakers),
        rate_limiters: map_size(state.rate_limiters),
        worker_id: state.worker_id
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      worker_id: state.worker_id,
      current_fetch: state.current_fetch,
      circuit_breaker_states: get_circuit_breaker_states(state.circuit_breakers),
      rate_limiter_states: get_rate_limiter_states(state.rate_limiters),
      stats: state.stats
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_info(:fetch_next, state) do
    case Prismatic.AutoCrawler.Planner.get_next_url(state.planner) do
      {:ok, url, metadata} ->
        new_state = start_fetch(url, metadata, state)
        {:noreply, new_state}

      {:empty} ->
        # No URLs available, wait and retry
        Process.send_after(self(), :fetch_next, @poll_interval)
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:fetch_result, url, result}, state) do
    new_state = process_fetch_result(url, result, state)
    # Continue with next fetch
    send(self(), :fetch_next)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:timeout, ref, :fetch_timeout}, state) do
    case state.current_fetch do
      %{timeout_ref: ^ref, url: url} ->
        Logger.warning("Fetch timeout for URL: #{url}")
        result = {:error, :timeout}
        new_state = process_fetch_result(url, result, state)
        send(self(), :fetch_next)
        {:noreply, new_state}

      _ ->
        # Stale timeout, ignore
        {:noreply, state}
    end
  end

  ## Private Functions

  @spec start_fetch(String.t(), map(), state()) :: state()
  defp start_fetch(url, metadata, state) do
    domain = extract_domain(url)

    # Check circuit breaker
    case check_circuit_breaker(domain, state.circuit_breakers, state.config.circuit_breaker) do
      {:allow, updated_breakers} ->
        # Check rate limiting
        case check_rate_limit(domain, state.rate_limiters) do
          {:allow, updated_limiters} ->
            # Start fetch
            timeout_ref =
              Process.send_after(
                self(),
                {:timeout, make_ref(), :fetch_timeout},
                state.config.request_timeout
              )

            current_fetch = %{
              url: url,
              started_at: DateTime.utc_now() |> DateTime.truncate(:second),
              timeout_ref: timeout_ref
            }

            new_state = %{
              state
              | circuit_breakers: updated_breakers,
                rate_limiters: updated_limiters,
                current_fetch: current_fetch
            }

            # Start async fetch
            Task.start(fn -> perform_fetch(url, metadata, self(), state.config) end)

            new_state

          {:rate_limited, delay_ms, updated_limiters} ->
            Logger.debug("Rate limited for domain #{domain}, waiting #{delay_ms}ms")

            # Put URL back and wait
            Prismatic.AutoCrawler.Planner.add_url(state.planner, url,
              priority: metadata.priority,
              discovered_from: metadata.discovered_from
            )

            Process.send_after(self(), :fetch_next, delay_ms)

            %{state | rate_limiters: updated_limiters}
        end

      {:circuit_open} ->
        Logger.warning("Circuit breaker open for domain #{domain}, failing URL: #{url}")

        # Mark as failed due to circuit breaker
        Prismatic.AutoCrawler.Planner.mark_failed(state.planner, url, "circuit_breaker_open")

        # Continue with next URL
        send(self(), :fetch_next)
        state
    end
  end

  @spec perform_fetch(String.t(), map(), pid(), config()) :: :ok
  defp perform_fetch(url, _metadata, worker_pid, config) do
    start_time = System.monotonic_time(:millisecond)

    headers = [
      {"User-Agent", config.user_agent},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      # Finch hands back the body as sent and decompresses nothing; advertising
      # gzip or deflate got compressed bytes parsed as an empty page (#2095).
      {"Accept-Encoding", "identity"},
      {"Connection", "close"}
    ]

    request_opts = [
      timeout: config.request_timeout,
      connect_timeout: config.connect_timeout,
      max_redirects: config.max_redirects
    ]

    result =
      case Finch.build(:get, url, headers) |> request_decoded(request_opts) do
        {:ok, %Finch.Response{status: status, headers: response_headers, body: body}} ->
          end_time = System.monotonic_time(:millisecond)
          duration_ms = end_time - start_time

          content_type = get_header_value(response_headers, "content-type", "text/html")
          content_length = byte_size(body)

          {:ok,
           %{
             status: status,
             headers: response_headers,
             body: body,
             content_type: content_type,
             content_length: content_length,
             duration_ms: duration_ms,
             crawl_duration_ms: duration_ms
           }}

        {:error, %Finch.Error{reason: reason}} ->
          {:error, reason}

        {:error, reason} ->
          {:error, reason}
      end

    send(worker_pid, {:fetch_result, url, result})
  end

  # Finch decodes nothing: a 2xx body whose content-encoding names anything but
  # identity is still compressed (a server that ignored `Accept-Encoding:
  # identity`) and would yield no links. It becomes
  # {:error, {:undecoded_content_encoding, codecs}} and the URL fails (#2095).
  # Other statuses keep their status for process_fetch_result, as in
  # WebFetch.Fetcher and PrismaticCrawler.HttpClient.
  @spec request_decoded(Finch.Request.t(), keyword()) ::
          {:ok, Finch.Response.t()} | {:error, Exception.t() | ContentEncoding.reason()}
  defp request_decoded(request, opts) do
    case Finch.request(request, Prismatic.Finch, opts) do
      {:ok, %Finch.Response{status: status} = response} when status in 200..299 ->
        ContentEncoding.ensure_decoded(response)

      other ->
        other
    end
  end

  @spec process_fetch_result(String.t(), {:ok, map()} | {:error, term()}, state()) :: state()
  defp process_fetch_result(url, result, state) do
    domain = extract_domain(url)

    # Cancel timeout if still active
    case state.current_fetch do
      %{timeout_ref: ref} ->
        Process.cancel_timer(ref)

      nil ->
        :ok
    end

    new_state = %{state | current_fetch: nil}

    case result do
      {:ok, response} ->
        # Success - update circuit breaker and stats
        updated_breakers = update_circuit_breaker_success(domain, state.circuit_breakers)
        updated_stats = update_stats_success(response, state.stats)

        # Extract discovered URLs from HTML
        discovered_urls = extract_urls_from_response(response, url)

        # Report success to planner
        crawl_result = %{
          discovered_urls: discovered_urls,
          response_code: response.status,
          content_type: response.content_type,
          crawl_duration_ms: response.duration_ms,
          error: nil
        }

        Prismatic.AutoCrawler.Planner.mark_completed(state.planner, url, crawl_result)

        %{new_state | circuit_breakers: updated_breakers, stats: updated_stats}

      {:error, reason} ->
        # Failure - update circuit breaker and stats
        updated_breakers =
          update_circuit_breaker_failure(
            domain,
            state.circuit_breakers,
            state.config.circuit_breaker
          )

        updated_stats = update_stats_failure(state.stats)

        # Report failure to planner
        error_reason =
          case reason do
            :timeout -> "request_timeout"
            :nxdomain -> "dns_resolution_failed"
            :econnrefused -> "connection_refused"
            other -> inspect(other)
          end

        Prismatic.AutoCrawler.Planner.mark_failed(state.planner, url, error_reason)

        %{new_state | circuit_breakers: updated_breakers, stats: updated_stats}
    end
  end

  @spec check_circuit_breaker(String.t(), map(), map()) ::
          {:allow, map()} | {:circuit_open}
  defp check_circuit_breaker(domain, circuit_breakers, config) do
    breaker =
      Map.get(circuit_breakers, domain, %{
        state: :closed,
        failure_count: 0,
        last_failure: nil,
        half_open_requests: 0
      })

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case breaker.state do
      :closed ->
        {:allow, circuit_breakers}

      :open ->
        # Check if reset timeout has passed
        if breaker.last_failure &&
             DateTime.diff(now, breaker.last_failure, :millisecond) >= config.reset_timeout do
          # Transition to half-open
          updated_breaker = %{breaker | state: :half_open, half_open_requests: 0}
          updated_breakers = Map.put(circuit_breakers, domain, updated_breaker)
          {:allow, updated_breakers}
        else
          {:circuit_open}
        end

      :half_open ->
        # Allow limited requests in half-open state
        if breaker.half_open_requests < config.half_open_max_requests do
          updated_breaker = %{breaker | half_open_requests: breaker.half_open_requests + 1}
          updated_breakers = Map.put(circuit_breakers, domain, updated_breaker)
          {:allow, updated_breakers}
        else
          {:circuit_open}
        end
    end
  end

  @spec check_rate_limit(String.t(), map()) ::
          {:allow, map()} | {:rate_limited, pos_integer(), map()}
  defp check_rate_limit(domain, rate_limiters) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    current_second = DateTime.to_unix(now)

    limiter =
      Map.get(rate_limiters, domain, %{
        domain: domain,
        requests_this_second: 0,
        current_second: current_second,
        max_requests_per_second: @default_rate_limit,
        last_request: nil,
        backoff_until: nil
      })

    # Check if in backoff period
    if limiter.backoff_until && DateTime.compare(now, limiter.backoff_until) == :lt do
      delay_ms = DateTime.diff(limiter.backoff_until, now, :millisecond)
      {:rate_limited, delay_ms, rate_limiters}
    else
      # Reset counter if new second
      updated_limiter =
        if limiter.current_second != current_second do
          %{limiter | requests_this_second: 0, current_second: current_second, backoff_until: nil}
        else
          limiter
        end

      # Check rate limit
      if updated_limiter.requests_this_second >= updated_limiter.max_requests_per_second do
        # Calculate delay until next second
        next_second = current_second + 1
        delay_ms = next_second * 1000 - System.system_time(:millisecond)
        {:rate_limited, max(delay_ms, 100), rate_limiters}
      else
        # Allow request
        final_limiter = %{
          updated_limiter
          | requests_this_second: updated_limiter.requests_this_second + 1,
            last_request: now
        }

        updated_limiters = Map.put(rate_limiters, domain, final_limiter)
        {:allow, updated_limiters}
      end
    end
  end

  @spec update_circuit_breaker_success(String.t(), map()) :: map()
  defp update_circuit_breaker_success(domain, circuit_breakers) do
    case Map.get(circuit_breakers, domain) do
      nil ->
        circuit_breakers

      breaker ->
        case breaker.state do
          :half_open ->
            # Successful request in half-open - close circuit
            updated_breaker = %{breaker | state: :closed, failure_count: 0, half_open_requests: 0}
            Map.put(circuit_breakers, domain, updated_breaker)

          :closed ->
            # Reset failure count on success
            if breaker.failure_count > 0 do
              updated_breaker = %{breaker | failure_count: 0}
              Map.put(circuit_breakers, domain, updated_breaker)
            else
              circuit_breakers
            end

          :open ->
            # Should not happen, but reset anyway
            circuit_breakers
        end
    end
  end

  @spec update_circuit_breaker_failure(String.t(), map(), map()) :: map()
  defp update_circuit_breaker_failure(domain, circuit_breakers, config) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    breaker =
      Map.get(circuit_breakers, domain, %{
        state: :closed,
        failure_count: 0,
        last_failure: nil,
        half_open_requests: 0
      })

    updated_failure_count = breaker.failure_count + 1

    updated_breaker =
      case breaker.state do
        :closed ->
          if updated_failure_count >= config.failure_threshold do
            %{breaker | state: :open, failure_count: updated_failure_count, last_failure: now}
          else
            %{breaker | failure_count: updated_failure_count, last_failure: now}
          end

        :half_open ->
          # Failure in half-open - back to open
          %{
            breaker
            | state: :open,
              failure_count: updated_failure_count,
              last_failure: now,
              half_open_requests: 0
          }

        :open ->
          %{breaker | failure_count: updated_failure_count, last_failure: now}
      end

    Map.put(circuit_breakers, domain, updated_breaker)
  end

  @spec update_stats_success(map(), map()) :: map()
  defp update_stats_success(response, stats) do
    new_request_count = stats.requests_made + 1
    new_success_count = stats.requests_successful + 1
    new_bytes = stats.bytes_downloaded + response.content_length

    # Update running average of response time
    current_avg = stats.avg_response_time_ms
    new_avg = (current_avg * stats.requests_made + response.duration_ms) / new_request_count

    %{
      stats
      | requests_made: new_request_count,
        requests_successful: new_success_count,
        bytes_downloaded: new_bytes,
        avg_response_time_ms: new_avg
    }
  end

  @spec update_stats_failure(map()) :: map()
  defp update_stats_failure(stats) do
    %{stats | requests_made: stats.requests_made + 1, requests_failed: stats.requests_failed + 1}
  end

  @spec extract_urls_from_response(map(), String.t()) :: [String.t()]
  defp extract_urls_from_response(response, base_url) do
    if String.contains?(response.content_type, "text/html") and response.status in 200..299 do
      case Floki.parse_document(response.body) do
        {:ok, document} ->
          # Extract links from href attributes
          links =
            Floki.find(document, "a")
            |> Floki.attribute("href")
            |> Enum.map(&resolve_url(&1, base_url))
            |> Enum.filter(&valid_url?/1)
            |> Enum.uniq()
            # Limit discovered URLs per page
            |> Enum.take(100)

          links

        {:error, _reason} ->
          []
      end
    else
      []
    end
  end

  @spec resolve_url(String.t(), String.t()) :: String.t() | nil
  defp resolve_url(url, base_url) do
    case URI.parse(url) do
      %URI{scheme: nil} ->
        # Relative URL - resolve against base
        URI.merge(base_url, url) |> URI.to_string()

      %URI{} ->
        # Absolute URL
        url
    end
  rescue
    error in [ArgumentError, FunctionClauseError, ErlangError] ->
      # ErlangError covers :uri_string failures raised by URI.parse/1 on
      # certain malformed binaries (OTP 25+), keeping resolve_url/2 total.
      Logger.warning(
        "[FetchWorker] resolve_url failed for #{inspect(url)} against #{inspect(base_url)}: " <>
          Exception.message(error)
      )

      nil
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(nil), do: false

  defp valid_url?(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host} when scheme in ["http", "https"] and not is_nil(host) ->
        not String.contains?(url, ["#", "javascript:", "mailto:"])

      _ ->
        false
    end
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    url
    |> URI.parse()
    |> Map.get(:host, "unknown")
  end

  @spec get_header_value([{String.t(), String.t()}], String.t(), String.t() | nil) ::
          String.t() | nil
  defp get_header_value(headers, header_name, default) do
    case Enum.find(headers, fn {name, _value} ->
           String.downcase(name) == String.downcase(header_name)
         end) do
      {_name, value} -> value
      nil -> default
    end
  end

  @spec get_circuit_breaker_states(map()) :: map()
  defp get_circuit_breaker_states(circuit_breakers) do
    Enum.into(circuit_breakers, %{}, fn {domain, breaker} ->
      {domain,
       %{
         state: breaker.state,
         failure_count: breaker.failure_count,
         last_failure: breaker.last_failure
       }}
    end)
  end

  @spec get_rate_limiter_states(map()) :: map()
  defp get_rate_limiter_states(rate_limiters) do
    Enum.into(rate_limiters, %{}, fn {domain, limiter} ->
      {domain,
       %{
         requests_this_second: limiter.requests_this_second,
         max_requests_per_second: limiter.max_requests_per_second,
         backoff_until: limiter.backoff_until
       }}
    end)
  end
end
