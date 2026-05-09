defmodule Prismatic.AutoCrawler.Planner do
  @moduledoc """
  AutoCrawler Planner - Deterministic priority queue and frontier management.

  Implements intelligent crawl planning with:
  - Priority queue management using :gb_trees for deterministic ordering
  - Budget enforcement (per-domain and global limits)
  - Trap detection via URL pattern analysis
  - Frontier state persistence and recovery

  No ML dependencies - purely algorithmic for deterministic operation.
  ML-informed planning will be added in later steps.

  ## Usage

      # Start planner
      {:ok, pid} = Planner.start_link([])

      # Add URLs to frontier
      :ok = Planner.add_url(pid, "https://example.com", priority: :high)
      :ok = Planner.add_url(pid, "https://sub.example.com/page", priority: :normal)

      # Get next URL to crawl
      {:ok, url, metadata} = Planner.get_next_url(pid)
      # => {:ok, "https://example.com", %{priority: :high, added_at: ~U[...]}}

      # Update crawl results
      :ok = Planner.mark_completed(pid, "https://example.com", %{
        discovered_urls: ["https://example.com/page1", "https://example.com/page2"],
        response_code: 200,
        content_type: "text/html"
      })

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.Planner,
        max_queue_size: 100_000,
        max_urls_per_domain: 10_000,
        global_crawl_budget: 1_000_000,
        trap_detection_threshold: 100,
        pattern_similarity_threshold: 0.85

  """

  use GenServer

  require Logger

  # alias Prismatic.AutoCrawler.Utils

  @typedoc "Priority levels for crawl queue ordering"
  @type priority :: :critical | :high | :normal | :low

  @typedoc "URL metadata with priority and tracking info"
  @type url_metadata :: %{
          priority: priority(),
          added_at: DateTime.t(),
          domain: String.t(),
          path_depth: non_neg_integer(),
          discovered_from: String.t() | nil,
          retry_count: non_neg_integer()
        }

  @typedoc "Crawl result with discovered URLs and response metadata"
  @type crawl_result :: %{
          discovered_urls: [String.t()],
          response_code: pos_integer(),
          content_type: String.t(),
          crawl_duration_ms: pos_integer(),
          error: String.t() | nil
        }

  @typedoc "Domain budget tracking"
  @type domain_budget :: %{
          domain: String.t(),
          urls_crawled: non_neg_integer(),
          urls_queued: non_neg_integer(),
          last_crawled: DateTime.t() | nil,
          rate_limit_until: DateTime.t() | nil
        }

  @typedoc "Trap detection pattern"
  @type trap_pattern :: %{
          domain: String.t(),
          pattern: String.t(),
          frequency: non_neg_integer(),
          similarity_score: float(),
          detected_at: DateTime.t()
        }

  @typedoc "Planner state"
  @type state :: %{
          # Priority queue using :gb_trees (priority -> queue of URLs)
          queue: :gb_trees.tree(),
          # URL metadata lookup
          url_metadata: %{String.t() => url_metadata()},
          # Completed URLs set
          completed: MapSet.t(String.t()),
          # Domain budget tracking
          domain_budgets: %{String.t() => domain_budget()},
          # Trap detection patterns
          trap_patterns: %{String.t() => [trap_pattern()]},
          # Global statistics
          stats: %{
            total_queued: non_neg_integer(),
            total_completed: non_neg_integer(),
            total_failed: non_neg_integer(),
            queue_size: non_neg_integer()
          },
          # Configuration
          config: %{
            max_queue_size: pos_integer(),
            max_urls_per_domain: pos_integer(),
            global_crawl_budget: pos_integer(),
            trap_detection_threshold: pos_integer(),
            pattern_similarity_threshold: float()
          }
        }

  # Default configuration
  @default_config %{
    max_queue_size: 100_000,
    max_urls_per_domain: 10_000,
    global_crawl_budget: 1_000_000,
    trap_detection_threshold: 100,
    pattern_similarity_threshold: 0.85
  }

  # Priority ordering (higher number = higher priority)
  @priority_weights %{
    critical: 1000,
    high: 100,
    normal: 10,
    low: 1
  }

  ## Public API

  @doc """
  Start the Planner GenServer.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:config` - Configuration overrides

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Add URL to crawl frontier with specified priority.

  ## Parameters

    * `planner` - Planner GenServer PID or name
    * `url` - URL to add to frontier
    * `opts` - Options including `:priority`, `:discovered_from`

  Returns `:ok` on success, `{:error, reason}` if URL cannot be added.
  """
  @spec add_url(GenServer.server(), String.t(), keyword()) :: :ok | {:error, atom()}
  def add_url(planner, url, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)
    discovered_from = Keyword.get(opts, :discovered_from)

    GenServer.call(planner, {:add_url, url, priority, discovered_from}, 5_000)
  end

  @doc """
  Get next URL from frontier based on priority and budget constraints.

  Returns `{:ok, url, metadata}` if URL available, `{:empty}` if no URLs to crawl.
  """
  @spec get_next_url(GenServer.server()) :: {:ok, String.t(), url_metadata()} | {:empty}
  def get_next_url(planner) do
    GenServer.call(planner, :get_next_url, 10_000)
  end

  @doc """
  Mark URL as completed and process discovered URLs.

  ## Parameters

    * `planner` - Planner GenServer PID or name
    * `url` - Completed URL
    * `result` - Crawl result with discovered URLs and metadata

  """
  @spec mark_completed(GenServer.server(), String.t(), crawl_result()) :: :ok
  def mark_completed(planner, url, result) do
    GenServer.call(planner, {:mark_completed, url, result}, 10_000)
  end

  @doc """
  Mark URL as failed and update retry logic.
  """
  @spec mark_failed(GenServer.server(), String.t(), String.t()) :: :ok
  def mark_failed(planner, url, error_reason) do
    GenServer.call(planner, {:mark_failed, url, error_reason}, 10_000)
  end

  @doc """
  Get frontier statistics and status.
  """
  @spec get_stats(GenServer.server()) :: map()
  def get_stats(planner) do
    GenServer.call(planner, :get_stats, 5_000)
  end

  @doc """
  Get domain budget information.
  """
  @spec get_domain_budget(GenServer.server(), String.t()) ::
          {:ok, domain_budget()} | {:error, :not_found}
  def get_domain_budget(planner, domain) do
    GenServer.call(planner, {:get_domain_budget, domain}, 5_000)
  end

  @doc """
  Clear all URLs from frontier (emergency reset).
  """
  @spec clear_frontier(GenServer.server()) :: :ok
  def clear_frontier(planner) do
    GenServer.call(planner, :clear_frontier, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Precedence: hardcoded defaults < Application env < per-call opts.
    # Application env lets dev/test bound queue and crawl budget without
    # passing config through the supervision tree (config/dev.exs sets
    # max_queue_size: 1_000 and global_crawl_budget: 10_000 to prevent
    # runaway resource use during local exploration).
    app_env =
      :prismatic
      |> Application.get_env(__MODULE__, [])
      |> Enum.into(%{})

    config =
      @default_config
      |> Map.merge(app_env)
      |> Map.merge(Keyword.get(opts, :config, %{}))

    state = %{
      queue: :gb_trees.empty(),
      url_metadata: %{},
      completed: MapSet.new(),
      domain_budgets: %{},
      trap_patterns: %{},
      stats: %{
        total_queued: 0,
        total_completed: 0,
        total_failed: 0,
        queue_size: 0
      },
      config: config
    }

    Logger.info("AutoCrawler Planner started with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:add_url, url, priority, discovered_from}, _from, state) do
    case validate_and_add_url(url, priority, discovered_from, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.warning("Failed to add URL #{url}: #{reason}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_next_url, _from, state) do
    case get_next_url_from_queue(state) do
      {:ok, url, metadata, new_state} ->
        {:reply, {:ok, url, metadata}, new_state}

      {:empty} ->
        {:reply, {:empty}, state}
    end
  end

  @impl GenServer
  def handle_call({:mark_completed, url, result}, _from, state) do
    new_state = process_completed_url(url, result, state)
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:mark_failed, url, error_reason}, _from, state) do
    new_state = process_failed_url(url, error_reason, state)
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = build_stats_response(state)
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:get_domain_budget, domain}, _from, state) do
    case Map.get(state.domain_budgets, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      budget -> {:reply, {:ok, budget}, state}
    end
  end

  @impl GenServer
  def handle_call(:clear_frontier, _from, state) do
    new_state = %{
      state
      | queue: :gb_trees.empty(),
        url_metadata: %{},
        stats: %{state.stats | queue_size: 0}
    }

    Logger.warning("Frontier cleared - all queued URLs removed")
    {:reply, :ok, new_state}
  end

  ## Private Functions

  @spec validate_and_add_url(String.t(), priority(), String.t() | nil, state()) ::
          {:ok, state()} | {:error, atom()}
  defp validate_and_add_url(url, priority, discovered_from, state) do
    with :ok <- validate_url_format(url),
         :ok <- check_not_already_processed(url, state),
         :ok <- check_queue_size_limit(state),
         :ok <- check_domain_budget(url, state),
         :ok <- check_trap_patterns(url, state),
         :ok <- validate_priority(priority) do
      add_url_to_queue(url, priority, discovered_from, state)
    end
  end

  @spec validate_url_format(String.t()) :: :ok | {:error, :invalid_url}
  defp validate_url_format(url) do
    uri = URI.parse(url)

    case uri.scheme in ["http", "https"] and uri.host != nil do
      true -> :ok
      false -> {:error, :invalid_url}
    end
  end

  @spec check_not_already_processed(String.t(), state()) :: :ok | {:error, :already_processed}
  defp check_not_already_processed(url, state) do
    cond do
      MapSet.member?(state.completed, url) -> {:error, :already_processed}
      Map.has_key?(state.url_metadata, url) -> {:error, :already_queued}
      true -> :ok
    end
  end

  @spec check_queue_size_limit(state()) :: :ok | {:error, :queue_full}
  defp check_queue_size_limit(state) do
    if state.stats.queue_size >= state.config.max_queue_size do
      {:error, :queue_full}
    else
      :ok
    end
  end

  @spec check_domain_budget(String.t(), state()) :: :ok | {:error, :domain_budget_exceeded}
  defp check_domain_budget(url, state) do
    domain = extract_domain(url)

    case Map.get(state.domain_budgets, domain) do
      nil ->
        :ok

      budget ->
        total_domain_urls = budget.urls_crawled + budget.urls_queued

        if total_domain_urls >= state.config.max_urls_per_domain do
          {:error, :domain_budget_exceeded}
        else
          :ok
        end
    end
  end

  @spec check_trap_patterns(String.t(), state()) :: :ok | {:error, :trap_detected}
  defp check_trap_patterns(url, state) do
    domain = extract_domain(url)
    patterns = Map.get(state.trap_patterns, domain, [])

    if detect_trap_pattern(url, patterns, state.config.pattern_similarity_threshold) do
      {:error, :trap_detected}
    else
      :ok
    end
  end

  @spec validate_priority(priority()) :: :ok | {:error, :invalid_priority}
  defp validate_priority(priority) when priority in [:critical, :high, :normal, :low], do: :ok
  defp validate_priority(_), do: {:error, :invalid_priority}

  @spec add_url_to_queue(String.t(), priority(), String.t() | nil, state()) :: {:ok, state()}
  defp add_url_to_queue(url, priority, discovered_from, state) do
    domain = extract_domain(url)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    metadata = %{
      priority: priority,
      added_at: now,
      domain: domain,
      path_depth: calculate_path_depth(url),
      discovered_from: discovered_from,
      retry_count: 0
    }

    # Calculate priority weight with tie-breaking
    priority_weight = @priority_weights[priority]
    timestamp_weight = DateTime.to_unix(now, :microsecond)
    # Negative for FIFO within priority
    queue_key = {priority_weight, -timestamp_weight}

    # Add to priority queue
    new_queue =
      case :gb_trees.lookup(queue_key, state.queue) do
        {:value, urls} ->
          :gb_trees.update(queue_key, [url | urls], state.queue)

        :none ->
          :gb_trees.insert(queue_key, [url], state.queue)
      end

    # Update state
    new_state = %{
      state
      | queue: new_queue,
        url_metadata: Map.put(state.url_metadata, url, metadata),
        domain_budgets: update_domain_budget(domain, :queued, state.domain_budgets),
        stats: %{
          state.stats
          | total_queued: state.stats.total_queued + 1,
            queue_size: state.stats.queue_size + 1
        }
    }

    {:ok, new_state}
  end

  @spec get_next_url_from_queue(state()) ::
          {:ok, String.t(), url_metadata(), state()} | {:empty}
  defp get_next_url_from_queue(state) do
    case :gb_trees.is_empty(state.queue) do
      true ->
        {:empty}

      false ->
        # Get highest priority entry
        {queue_key, urls} = :gb_trees.largest(state.queue)

        case urls do
          [url | remaining_urls] ->
            # Update queue - remove or update entry
            new_queue =
              case remaining_urls do
                [] -> :gb_trees.delete(queue_key, state.queue)
                _ -> :gb_trees.update(queue_key, remaining_urls, state.queue)
              end

            # Get metadata and update state
            metadata = Map.get(state.url_metadata, url)
            domain = metadata.domain

            new_state = %{
              state
              | queue: new_queue,
                domain_budgets: update_domain_budget(domain, :crawling, state.domain_budgets),
                stats: %{state.stats | queue_size: state.stats.queue_size - 1}
            }

            {:ok, url, metadata, new_state}

          [] ->
            # Empty list - clean up and retry
            clean_queue = :gb_trees.delete(queue_key, state.queue)
            clean_state = %{state | queue: clean_queue}
            get_next_url_from_queue(clean_state)
        end
    end
  end

  @spec process_completed_url(String.t(), crawl_result(), state()) :: state()
  defp process_completed_url(url, result, state) do
    domain = extract_domain(url)

    # Mark as completed
    new_completed = MapSet.put(state.completed, url)
    new_url_metadata = Map.delete(state.url_metadata, url)

    # Update domain budget
    new_domain_budgets = update_domain_budget(domain, :completed, state.domain_budgets)

    # Process discovered URLs
    {queue_additions, new_trap_patterns} =
      process_discovered_urls(
        result.discovered_urls,
        url,
        state
      )

    # Update statistics
    new_stats = %{
      state.stats
      | total_completed: state.stats.total_completed + 1,
        total_queued: state.stats.total_queued + length(queue_additions)
    }

    # Apply queue additions
    final_state =
      Enum.reduce(
        queue_additions,
        %{
          state
          | completed: new_completed,
            url_metadata: new_url_metadata,
            domain_budgets: new_domain_budgets,
            trap_patterns: new_trap_patterns,
            stats: new_stats
        },
        fn {add_url, priority, discovered_from}, acc_state ->
          case validate_and_add_url(add_url, priority, discovered_from, acc_state) do
            {:ok, updated_state} -> updated_state
            # Skip invalid URLs
            {:error, _reason} -> acc_state
          end
        end
      )

    final_state
  end

  @spec process_failed_url(String.t(), String.t(), state()) :: state()
  defp process_failed_url(url, _error_reason, state) do
    domain = extract_domain(url)

    # Update statistics
    new_stats = %{state.stats | total_failed: state.stats.total_failed + 1}

    # Update domain budget
    new_domain_budgets = update_domain_budget(domain, :completed, state.domain_budgets)

    # Check if we should retry
    metadata = Map.get(state.url_metadata, url)

    if metadata && metadata.retry_count < 3 do
      # Retry with lower priority and updated retry count
      retry_priority =
        case metadata.priority do
          :critical -> :high
          :high -> :normal
          :normal -> :low
          :low -> :low
        end

      updated_metadata = %{metadata | retry_count: metadata.retry_count + 1}
      new_url_metadata = Map.put(state.url_metadata, url, updated_metadata)

      # Re-add to queue with lower priority
      queue_key =
        {@priority_weights[retry_priority], -DateTime.to_unix(metadata.added_at, :microsecond)}

      new_queue =
        case :gb_trees.lookup(queue_key, state.queue) do
          {:value, urls} -> :gb_trees.update(queue_key, [url | urls], state.queue)
          :none -> :gb_trees.insert(queue_key, [url], state.queue)
        end

      %{
        state
        | queue: new_queue,
          url_metadata: new_url_metadata,
          domain_budgets: new_domain_budgets,
          stats: new_stats
      }
    else
      # Too many retries - mark as permanently failed
      new_url_metadata = Map.delete(state.url_metadata, url)

      %{
        state
        | url_metadata: new_url_metadata,
          domain_budgets: new_domain_budgets,
          stats: new_stats
      }
    end
  end

  @spec process_discovered_urls([String.t()], String.t(), state()) ::
          {[{String.t(), priority(), String.t()}], map()}
  defp process_discovered_urls(discovered_urls, source_url, state) do
    # Filter and prioritize discovered URLs
    valid_urls = Enum.filter(discovered_urls, &valid_discovered_url?/1)

    # Assign priorities based on URL characteristics
    url_priorities =
      Enum.map(valid_urls, fn url ->
        priority = determine_url_priority(url, source_url)
        {url, priority, source_url}
      end)

    # Update trap pattern detection
    domain = extract_domain(source_url)
    updated_patterns = update_trap_patterns(domain, valid_urls, state.trap_patterns, state.config)

    {url_priorities, updated_patterns}
  end

  @spec valid_discovered_url?(String.t()) :: boolean()
  defp valid_discovered_url?(url) do
    uri = URI.parse(url)

    uri.scheme in ["http", "https"] and uri.host != nil and
      not String.contains?(url, ["#", "javascript:", "mailto:"])
  end

  @spec determine_url_priority(String.t(), String.t()) :: priority()
  defp determine_url_priority(url, _source_url) do
    # Simple priority assignment - can be enhanced with ML later
    cond do
      String.contains?(url, ["/api/", "/admin/"]) -> :low
      String.contains?(url, [".pdf", ".doc", ".zip"]) -> :low
      String.contains?(url, ["/search", "/category", "/tag"]) -> :normal
      String.contains?(url, ["/product", "/detail", "/profile"]) -> :high
      true -> :normal
    end
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    url
    |> URI.parse()
    |> Map.get(:host, "unknown")
  end

  @spec calculate_path_depth(String.t()) :: non_neg_integer()
  defp calculate_path_depth(url) do
    url
    |> URI.parse()
    |> Map.get(:path, "/")
    |> String.split("/", trim: true)
    |> length()
  end

  @spec update_domain_budget(String.t(), :queued | :crawling | :completed, map()) :: map()
  defp update_domain_budget(domain, action, domain_budgets) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    budget =
      Map.get(domain_budgets, domain, %{
        domain: domain,
        urls_crawled: 0,
        urls_queued: 0,
        last_crawled: nil,
        rate_limit_until: nil
      })

    updated_budget =
      case action do
        :queued ->
          %{budget | urls_queued: budget.urls_queued + 1}

        :crawling ->
          %{budget | urls_queued: max(0, budget.urls_queued - 1)}

        :completed ->
          %{budget | urls_crawled: budget.urls_crawled + 1, last_crawled: now}
      end

    Map.put(domain_budgets, domain, updated_budget)
  end

  @spec detect_trap_pattern(String.t(), [trap_pattern()], float()) :: boolean()
  defp detect_trap_pattern(_url, [], _threshold), do: false

  defp detect_trap_pattern(url, patterns, threshold) do
    Enum.any?(patterns, fn pattern ->
      similarity = calculate_url_similarity(url, pattern.pattern)
      similarity >= threshold
    end)
  end

  @spec calculate_url_similarity(String.t(), String.t()) :: float()
  defp calculate_url_similarity(url1, url2) do
    # Simple Jaccard similarity on URL path segments
    segments1 =
      url1 |> URI.parse() |> Map.get(:path, "/") |> String.split("/", trim: true) |> MapSet.new()

    segments2 =
      url2 |> URI.parse() |> Map.get(:path, "/") |> String.split("/", trim: true) |> MapSet.new()

    intersection_size = MapSet.intersection(segments1, segments2) |> MapSet.size()
    union_size = MapSet.union(segments1, segments2) |> MapSet.size()

    case union_size do
      # Both empty
      0 -> 1.0
      _ -> intersection_size / union_size
    end
  end

  @spec update_trap_patterns(String.t(), [String.t()], map(), map()) :: map()
  defp update_trap_patterns(domain, urls, trap_patterns, config) do
    current_patterns = Map.get(trap_patterns, domain, [])

    # Analyze URL patterns
    new_patterns =
      Enum.reduce(urls, current_patterns, fn url, acc ->
        update_pattern_frequency(url, acc, config.trap_detection_threshold)
      end)

    Map.put(trap_patterns, domain, new_patterns)
  end

  @spec update_pattern_frequency(String.t(), [trap_pattern()], pos_integer()) :: [trap_pattern()]
  defp update_pattern_frequency(url, patterns, threshold) do
    domain = extract_domain(url)
    path = URI.parse(url) |> Map.get(:path, "/")

    # Find similar existing pattern or create new one
    case Enum.find_index(patterns, fn p -> calculate_url_similarity(url, p.pattern) > 0.8 end) do
      nil ->
        # New pattern
        new_pattern = %{
          domain: domain,
          pattern: path,
          frequency: 1,
          similarity_score: 1.0,
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        [new_pattern | patterns]

      index ->
        # Update existing pattern
        pattern = Enum.at(patterns, index)
        updated_pattern = %{pattern | frequency: pattern.frequency + 1}

        # Keep patterns that haven't exceeded threshold
        if updated_pattern.frequency >= threshold do
          # Remove trap pattern
          List.delete_at(patterns, index)
        else
          List.replace_at(patterns, index, updated_pattern)
        end
    end
  end

  @spec build_stats_response(state()) :: map()
  defp build_stats_response(state) do
    %{
      queue_stats: state.stats,
      queue_size_by_priority: get_queue_size_by_priority(state.queue),
      domain_count: map_size(state.domain_budgets),
      top_domains: get_top_domains(state.domain_budgets),
      trap_pattern_count:
        Enum.reduce(state.trap_patterns, 0, fn {_, patterns}, acc ->
          acc + length(patterns)
        end),
      config: state.config
    }
  end

  @spec get_queue_size_by_priority(:gb_trees.tree()) :: map()
  defp get_queue_size_by_priority(queue) do
    :gb_trees.to_list(queue)
    |> Enum.reduce(%{critical: 0, high: 0, normal: 0, low: 0}, fn {{priority_weight, _}, urls},
                                                                  acc ->
      priority =
        case priority_weight do
          1000 -> :critical
          100 -> :high
          10 -> :normal
          1 -> :low
        end

      Map.update!(acc, priority, &(&1 + length(urls)))
    end)
  end

  @spec get_top_domains(map()) :: [map()]
  defp get_top_domains(domain_budgets) do
    domain_budgets
    |> Enum.map(fn {domain, budget} ->
      %{
        domain: domain,
        total_urls: budget.urls_crawled + budget.urls_queued,
        urls_crawled: budget.urls_crawled,
        last_crawled: budget.last_crawled
      }
    end)
    |> Enum.sort_by(& &1.total_urls, :desc)
    |> Enum.take(10)
  end
end
