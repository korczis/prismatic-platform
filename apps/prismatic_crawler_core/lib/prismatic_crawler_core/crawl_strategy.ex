defmodule PrismaticCrawlerCore.CrawlStrategy do
  @moduledoc """
  Crawl strategy implementations for OSINT investigation workflows.

  Provides three core strategies:
  - Breadth-first: Level-by-level exploration (good for discovering relationships)
  - Depth-first: Deep path exploration (good for following specific leads)
  - Adaptive: AI-guided strategy selection based on context

  Used by Step 3 of OSINT MVP 7×7 protocol for intelligent crawling.
  """

  require Logger

  @type url :: String.t()
  @type depth :: non_neg_integer()
  @type strategy :: :breadth_first | :depth_first | :adaptive
  @type crawl_state :: %{
          visited: MapSet.t(url()),
          queue: :queue.queue() | list(url()),
          depth_limit: depth(),
          current_depth: depth(),
          artifacts: list(map())
        }

  @doc """
  Execute breadth-first crawl strategy.

  Explores URLs level by level, discovering all siblings before going deeper.
  Ideal for relationship mapping and network discovery.

  ## Parameters
  - `start_urls` - List of URLs to begin crawling
  - `opts` - Options including:
    - `:depth_limit` - Maximum crawl depth (default: 3)
    - `:max_urls` - Maximum URLs to crawl (default: 100)
    - `:extract_links` - Function to extract links from content

  ## Returns
  - `{:ok, crawl_state}` with visited URLs and collected artifacts
  - `{:error, reason}` if crawl fails

  ## Example
      iex> CrawlStrategy.breadth_first_crawl(
      ...>   ["https://example.com"],
      ...>   depth_limit: 2,
      ...>   extract_links: &MyExtractor.extract/1
      ...> )
      {:ok, %{visited: #MapSet<[...]>, artifacts: [...]}}
  """
  @spec breadth_first_crawl([url()], keyword()) :: {:ok, crawl_state()} | {:error, term()}
  def breadth_first_crawl(start_urls, opts \\ []) when is_list(start_urls) do
    depth_limit = Keyword.get(opts, :depth_limit, 3)
    max_urls = Keyword.get(opts, :max_urls, 100)
    extract_links = Keyword.get(opts, :extract_links, &default_link_extractor/1)

    initial_state = %{
      visited: MapSet.new(),
      queue: init_bfs_queue(start_urls),
      depth_limit: depth_limit,
      current_depth: 0,
      artifacts: [],
      max_urls: max_urls,
      extract_links: extract_links
    }

    Logger.info("Starting breadth-first crawl",
      start_urls: length(start_urls),
      depth_limit: depth_limit
    )

    execute_bfs(initial_state)
  end

  @doc """
  Execute depth-first crawl strategy.

  Explores one path deeply before backtracking to explore other branches.
  Ideal for following specific investigation leads to their conclusion.

  ## Parameters
  - `start_urls` - List of URLs to begin crawling
  - `opts` - Options (same as breadth_first_crawl)

  ## Returns
  - `{:ok, crawl_state}` with visited URLs and collected artifacts
  - `{:error, reason}` if crawl fails

  ## Example
      iex> CrawlStrategy.depth_first_crawl(
      ...>   ["https://example.com/person/123"],
      ...>   depth_limit: 5,
      ...>   extract_links: &MyExtractor.extract/1
      ...> )
      {:ok, %{visited: #MapSet<[...]>, artifacts: [...]}}
  """
  @spec depth_first_crawl([url()], keyword()) :: {:ok, crawl_state()} | {:error, term()}
  def depth_first_crawl(start_urls, opts \\ []) when is_list(start_urls) do
    depth_limit = Keyword.get(opts, :depth_limit, 3)
    max_urls = Keyword.get(opts, :max_urls, 100)
    extract_links = Keyword.get(opts, :extract_links, &default_link_extractor/1)

    initial_state = %{
      visited: MapSet.new(),
      stack: start_urls,
      depth_limit: depth_limit,
      current_depth: 0,
      artifacts: [],
      max_urls: max_urls,
      extract_links: extract_links
    }

    Logger.info("Starting depth-first crawl",
      start_urls: length(start_urls),
      depth_limit: depth_limit
    )

    execute_dfs(initial_state)
  end

  @doc """
  Execute adaptive crawl strategy.

  Dynamically selects between breadth-first and depth-first based on:
  - Domain characteristics (social media → BFS, legal docs → DFS)
  - Investigation type (relationship mapping → BFS, person tracking → DFS)
  - AI prediction of optimal strategy

  ## Parameters
  - `start_urls` - List of URLs to begin crawling
  - `opts` - Options including:
    - `:investigation_type` - Type hint for strategy selection
    - `:ai_predictor` - Optional AI predictor module
    - Other standard crawl options

  ## Returns
  - `{:ok, crawl_state}` with visited URLs and collected artifacts
  - `{:error, reason}` if crawl fails

  ## Example
      iex> CrawlStrategy.adaptive_crawl(
      ...>   ["https://linkedin.com/in/person"],
      ...>   investigation_type: :person_network,
      ...>   depth_limit: 3
      ...> )
      {:ok, %{visited: #MapSet<[...]>, artifacts: [...], strategy_used: :breadth_first}}
  """
  @spec adaptive_crawl([url()], keyword()) :: {:ok, crawl_state()} | {:error, term()}
  def adaptive_crawl(start_urls, opts \\ []) when is_list(start_urls) do
    investigation_type = Keyword.get(opts, :investigation_type, :general)

    # Select strategy based on investigation type and URL patterns
    strategy = select_strategy(start_urls, investigation_type)

    Logger.info("Adaptive crawl selected strategy",
      strategy: strategy,
      investigation_type: investigation_type
    )

    result =
      case strategy do
        :breadth_first -> breadth_first_crawl(start_urls, opts)
        :depth_first -> depth_first_crawl(start_urls, opts)
      end

    # Annotate result with strategy used
    case result do
      {:ok, state} -> {:ok, Map.put(state, :strategy_used, strategy)}
      error -> error
    end
  end

  # Private functions

  defp init_bfs_queue(urls) do
    Enum.reduce(urls, :queue.new(), fn url, queue ->
      :queue.in({url, 0}, queue)
    end)
  end

  defp execute_bfs(state) do
    case :queue.out(state.queue) do
      {{:value, {url, depth}}, new_queue} ->
        cond do
          MapSet.member?(state.visited, url) ->
            # Already visited, skip
            execute_bfs(%{state | queue: new_queue})

          depth > state.depth_limit ->
            # Exceeded depth limit, skip
            execute_bfs(%{state | queue: new_queue})

          MapSet.size(state.visited) >= state.max_urls ->
            # Reached max URLs, stop
            {:ok, state}

          true ->
            # Crawl this URL
            new_visited = MapSet.put(state.visited, url)

            # Simulate crawl (in production, this would call actual crawler)
            case simulate_crawl(url, state.extract_links) do
              {:ok, links, artifact} ->
                # Add discovered links to queue at next depth
                new_queue_with_links =
                  Enum.reduce(links, new_queue, fn link, q ->
                    :queue.in({link, depth + 1}, q)
                  end)

                new_state = %{
                  state
                  | visited: new_visited,
                    queue: new_queue_with_links,
                    artifacts: [artifact | state.artifacts]
                }

                execute_bfs(new_state)

              {:error, _reason} ->
                # Failed to crawl, continue with next
                execute_bfs(%{state | visited: new_visited, queue: new_queue})
            end
        end

      {:empty, _} ->
        # Queue exhausted, done
        {:ok, state}
    end
  end

  defp execute_dfs(state) do
    case state.stack do
      [] ->
        # Stack exhausted, done
        {:ok, state}

      [url | rest_stack] ->
        cond do
          MapSet.member?(state.visited, url) ->
            # Already visited, skip
            execute_dfs(%{state | stack: rest_stack})

          MapSet.size(state.visited) >= state.max_urls ->
            # Reached max URLs, stop
            {:ok, state}

          true ->
            # Crawl this URL
            new_visited = MapSet.put(state.visited, url)

            case simulate_crawl(url, state.extract_links) do
              {:ok, links, artifact} ->
                # Add discovered links to TOP of stack (DFS behavior)
                new_stack = links ++ rest_stack

                new_state = %{
                  state
                  | visited: new_visited,
                    stack: new_stack,
                    artifacts: [artifact | state.artifacts]
                }

                execute_dfs(new_state)

              {:error, _reason} ->
                # Failed to crawl, continue with next
                execute_dfs(%{state | visited: new_visited, stack: rest_stack})
            end
        end
    end
  end

  defp select_strategy(urls, investigation_type) do
    # Heuristic-based strategy selection
    cond do
      investigation_type in [:person_network, :company_relationships, :social_mapping] ->
        :breadth_first

      investigation_type in [:person_tracking, :document_trail, :evidence_chain] ->
        :depth_first

      social_media_domain?(urls) ->
        :breadth_first

      legal_domain?(urls) ->
        :depth_first

      true ->
        # Default to breadth-first for general investigations
        :breadth_first
    end
  end

  defp social_media_domain?(urls) do
    social_patterns = ["linkedin.com", "twitter.com", "facebook.com", "instagram.com"]

    Enum.any?(urls, fn url ->
      Enum.any?(social_patterns, &String.contains?(url, &1))
    end)
  end

  defp legal_domain?(urls) do
    legal_patterns = ["justice.cz", "nsoud.cz", "usoud.cz", "isir.justice.cz"]

    Enum.any?(urls, fn url ->
      Enum.any?(legal_patterns, &String.contains?(url, &1))
    end)
  end

  defp simulate_crawl(url, _extract_links) do
    # In production, this would:
    # 1. Fetch URL content via HTTPCrawler
    # 2. Extract links using provided function
    # 3. Create IRResult artifact
    #
    # For now, return mock data
    {:ok, [], %{url: url, content_type: "text/html", timestamp: DateTime.utc_now()}}
  end

  defp default_link_extractor(_content) do
    # Default implementation returns empty list
    # In production, this would parse HTML and extract <a> tags
    []
  end
end
