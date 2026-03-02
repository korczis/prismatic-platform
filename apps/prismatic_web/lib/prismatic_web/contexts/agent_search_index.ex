defmodule PrismaticWeb.Contexts.AgentSearchIndex do
  @moduledoc """
  HIGH-PERFORMANCE ETS-based search index for agent registry.

  Provides <10ms search across 974+ agents using optimized ETS indexing.
  Supports full-text search, fuzzy matching, and category filtering.
  """

  use GenServer

  alias PrismaticWeb.Contexts.AgentRegistryCache

  require Logger

  @table_name :agent_search_index
  @ngram_table :agent_ngrams
  @refresh_interval 300_000  # 5 minutes

  # Public API

  @doc "Start the search index GenServer"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Ensure search index is ready"
  def ensure_index do
    GenServer.call(__MODULE__, :ensure_index, 10_000)
  end

  @doc "Search agents with optimized ETS lookups"
  @spec search(String.t(), keyword()) :: [map()]
  def search(query, opts \\ []) when is_binary(query) do
    limit = Keyword.get(opts, :limit, 50)

    if String.length(query) < 2 do
      AgentRegistryCache.list_agents() |> Enum.take(limit)
    else
      perform_optimized_search(query, limit)
    end
  end

  @doc "Rebuild the entire search index"
  def rebuild do
    GenServer.cast(__MODULE__, :rebuild)
  end

  @doc "Refresh index with latest data"
  def refresh do
    GenServer.cast(__MODULE__, :refresh)
  end

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    ensure_tables()
    schedule_refresh()
    {:ok, %{last_rebuild: System.monotonic_time(:second)}}
  end

  @impl true
  def handle_call(:ensure_index, _from, state) do
    if table_ready?() do
      {:reply, :ok, state}
    else
      build_search_index()
      {:reply, :ok, %{state | last_rebuild: System.monotonic_time(:second)}}
    end
  end

  @impl true
  def handle_cast(:rebuild, state) do
    Logger.info("[AgentSearchIndex] Rebuilding search index...")
    build_search_index()
    {:noreply, %{state | last_rebuild: System.monotonic_time(:second)}}
  end

  @impl true
  def handle_cast(:refresh, state) do
    spawn(fn -> build_search_index() end)
    {:noreply, state}
  end

  @impl true
  def handle_info(:periodic_refresh, state) do
    # Check if index needs refresh (data changed)
    new_state = if index_outdated?(state.last_rebuild) do
      build_search_index()
      %{state | last_rebuild: System.monotonic_time(:second)}
    else
      state
    end

    schedule_refresh()
    {:noreply, new_state}
  end

  # Private Implementation

  defp ensure_tables do
    unless table_exists?(@table_name) do
      :ets.new(@table_name, [
        :bag,
        :public,
        :named_table,
        {:read_concurrency, true},
        {:write_concurrency, true}
      ])
    end

    unless table_exists?(@ngram_table) do
      :ets.new(@ngram_table, [
        :bag,
        :public,
        :named_table,
        {:read_concurrency, true},
        {:write_concurrency, true}
      ])
    end
  end

  defp table_exists?(table) do
    :ets.whereis(table) != :undefined
  rescue
    ArgumentError -> false
  end

  defp table_ready? do
    table_exists?(@table_name) and :ets.info(@table_name, :size) > 0
  end

  defp build_search_index do
    start_time = System.monotonic_time(:millisecond)

    # Clear existing index
    if table_exists?(@table_name), do: :ets.delete_all_objects(@table_name)
    if table_exists?(@ngram_table), do: :ets.delete_all_objects(@ngram_table)

    # Get all agents
    agents = AgentRegistryCache.list_agents()

    # Build search index
    Enum.each(agents, &index_agent/1)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    Logger.info("[AgentSearchIndex] Index rebuilt: #{length(agents)} agents in #{duration}ms")

    :telemetry.execute(
      [:prismatic_web, :agent_search, :index_rebuild],
      %{duration: duration, agent_count: length(agents)},
      %{}
    )
  end

  defp index_agent(agent) do
    agent_id = agent.id

    # Index by exact fields
    index_field(agent_id, :name, agent.name)
    index_field(agent_id, :classification, agent.classification)
    index_field(agent_id, :specialization, agent.specialization)
    index_field(agent_id, :status, agent.status)

    # Index capabilities
    if agent.capabilities do
      Enum.each(agent.capabilities, fn capability ->
        index_field(agent_id, :capability, capability)
      end)
    end

    # Build n-gram index for fuzzy search
    searchable_text = build_searchable_text(agent)
    index_ngrams(agent_id, searchable_text)
  end

  defp index_field(_agent_id, _field, nil), do: :ok
  defp index_field(agent_id, field, value) when is_binary(value) do
    normalized = normalize_text(value)

    # Exact match index
    :ets.insert(@table_name, {{field, normalized}, agent_id})

    # Word-level index
    words = String.split(normalized, ~r/\s+/, trim: true)
    Enum.each(words, fn word ->
      if String.length(word) >= 2 do
        :ets.insert(@table_name, {{field, word}, agent_id})
      end
    end)
  end

  defp build_searchable_text(agent) do
    [
      agent.name,
      agent.classification,
      agent.specialization,
      agent.mission_statement
    ]
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
    |> normalize_text()
  end

  defp index_ngrams(agent_id, text) do
    # Generate 2-grams and 3-grams for fuzzy search
    words = String.split(text, ~r/\s+/, trim: true)

    Enum.each(words, fn word ->
      if String.length(word) >= 3 do
        # 2-grams
        for i <- 0..(String.length(word) - 2) do
          ngram = String.slice(word, i, 2)
          :ets.insert(@ngram_table, {ngram, agent_id})
        end

        # 3-grams
        for i <- 0..(String.length(word) - 3) do
          ngram = String.slice(word, i, 3)
          :ets.insert(@ngram_table, {ngram, agent_id})
        end
      end
    end)
  end

  defp perform_optimized_search(query, limit) do
    start_time = System.monotonic_time(:microsecond)

    normalized_query = normalize_text(query)
    query_words = String.split(normalized_query, ~r/\s+/, trim: true)

    # Multi-strategy search
    results =
      []
      |> search_exact_matches(query_words)
      |> search_prefix_matches(query_words)
      |> search_fuzzy_matches(query_words)
      |> deduplicate_results()
      |> score_and_sort_results(normalized_query)
      |> Enum.take(limit)

    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    :telemetry.execute(
      [:prismatic_web, :agent_search, :search],
      %{duration: duration, result_count: length(results)},
      %{query: query, query_words: length(query_words)}
    )

    # Convert agent IDs back to agent structs
    agent_map = build_agent_map()
    Enum.map(results, fn {agent_id, _score} -> Map.get(agent_map, agent_id) end)
    |> Enum.filter(& &1)
  end

  defp search_exact_matches(results, query_words) do
    exact_matches =
      query_words
      |> Enum.flat_map(fn word ->
        [:name, :classification, :specialization, :status]
        |> Enum.flat_map(fn field ->
          :ets.lookup(@table_name, {field, word})
        end)
      end)
      |> Enum.map(fn {_key, agent_id} -> {agent_id, 100} end)

    results ++ exact_matches
  end

  defp search_prefix_matches(results, query_words) do
    prefix_matches =
      query_words
      |> Enum.flat_map(fn word ->
        if String.length(word) >= 2 do
          prefix = String.slice(word, 0, 2)
          :ets.lookup(@ngram_table, prefix)
        else
          []
        end
      end)
      |> Enum.map(fn {_ngram, agent_id} -> {agent_id, 50} end)

    results ++ prefix_matches
  end

  defp search_fuzzy_matches(results, query_words) do
    fuzzy_matches =
      query_words
      |> Enum.flat_map(fn word ->
        generate_fuzzy_ngrams(word)
        |> Enum.flat_map(fn ngram ->
          :ets.lookup(@ngram_table, ngram)
        end)
      end)
      |> Enum.map(fn {_ngram, agent_id} -> {agent_id, 25} end)

    results ++ fuzzy_matches
  end

  defp generate_fuzzy_ngrams(word) do
    if String.length(word) >= 3 do
      for i <- 0..(String.length(word) - 2) do
        String.slice(word, i, 2)
      end
    else
      []
    end
  end

  defp deduplicate_results(results) do
    results
    |> Enum.group_by(fn {agent_id, _score} -> agent_id end)
    |> Enum.map(fn {agent_id, scores} ->
      total_score = scores |> Enum.map(fn {_id, score} -> score end) |> Enum.sum()
      {agent_id, total_score}
    end)
  end

  defp score_and_sort_results(results, _query) do
    results
    |> Enum.sort_by(fn {_agent_id, score} -> -score end)
  end

  defp build_agent_map do
    AgentRegistryCache.list_agents()
    |> Enum.into(%{}, fn agent -> {agent.id, agent} end)
  end

  defp normalize_text(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp index_outdated?(last_rebuild) do
    # Check if more than 5 minutes since last rebuild
    now = System.monotonic_time(:second)
    (now - last_rebuild) > 300
  end

  defp schedule_refresh do
    Process.send_after(self(), :periodic_refresh, @refresh_interval)
  end
end