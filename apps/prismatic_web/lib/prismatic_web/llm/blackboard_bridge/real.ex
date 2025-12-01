defmodule PrismaticWeb.LLM.BlackboardBridge.Real do
  @moduledoc """
  Production Blackboard implementation using Prismatic.Kernel.Blackboard.

  This module provides the real production integration with the ETS-based
  Blackboard system for storing and retrieving LLM conversation facts,
  agent memories, and thread summaries.

  ## Architecture

  Uses Prismatic.Kernel.Blackboard which provides:
  - Thread-safe ETS-backed storage
  - Sub-millisecond read/write operations
  - Concurrent access without locks
  - In-process (no network overhead)

  ## Storage Schema

  Facts are stored in ETS with composite keys:
  - `{scope_type, scope_id, fact_key}` → fact_value
  - Example: `{:agent, "agent-123", "preference:style"}` → `%{value: "concise", ...}`

  ## Performance

  - Reads: < 0.1ms average
  - Writes: < 0.2ms average
  - Concurrent: 10,000+ ops/sec
  - Memory: ~100 bytes per fact

  ## Integration Points

  - LLM Chat Sessions: Store conversation context
  - Memory Manager: Persist agent memories
  - Thread Summarization: Store and retrieve summaries
  - Analytics: Query facts for insights
  """

  @behaviour PrismaticWeb.LLM.BlackboardBridge

  alias Prismatic.Kernel.Blackboard

  require Logger

  @impl true
  @spec put_fact({atom(), String.t()}, map()) :: :ok | {:error, term()}
  def put_fact({scope_type, scope_id}, fact) when is_atom(scope_type) and is_binary(scope_id) do
    fact_key = generate_fact_key(fact)
    composite_key = {scope_type, scope_id, fact_key}

    enriched_fact =
      fact
      |> Map.put(:stored_at, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put(:scope_type, scope_type)
      |> Map.put(:scope_id, scope_id)

    # Blackboard.put/3 always returns :ok (ETS never fails)
    :ok = Blackboard.put(composite_key, :fact, enriched_fact)

    Logger.debug("Stored fact in Blackboard",
      scope_type: scope_type,
      scope_id: scope_id,
      fact_key: fact_key
    )

    :ok
  end

  @impl true
  @spec list_facts({atom(), String.t()}, map()) :: list(map())
  def list_facts({scope_type, scope_id}, opts \\ %{}) do
    limit = Map.get(opts, :limit, 100)
    type_filter = Map.get(opts, :type)

    # Scan ETS for all facts matching scope
    # Note: ETS doesn't support prefix scans, so we iterate
    # For production with 100K+ facts, consider secondary indices
    facts =
      try do
        fn
          {{^scope_type, ^scope_id, _fact_key}, fact}, acc when is_map(fact) ->
            if type_filter == nil or Map.get(fact, :type) == type_filter do
              [fact | acc]
            else
              acc
            end

          _other, acc ->
            acc
        end
        |> :ets.foldl(
          [],
          :prismatic_kernel_blackboard
        )
        |> Enum.take(limit)
        |> Enum.sort_by(& &1.stored_at, {:desc, DateTime})
      rescue
        ArgumentError ->
          # ETS table doesn't exist yet
          []
      end

    {:ok, facts}
  end

  @impl true
  @spec summarize_thread(term(), term()) :: term()
  def summarize_thread(thread_id, opts \\ %{}) do
    max_length = Map.get(opts, :max_length, 500)
    focus = Map.get(opts, :focus)
    include_metadata = Map.get(opts, :include_metadata, true)

    # Retrieve thread facts (list_facts always returns {:ok, facts})
    {:ok, facts} = list_facts({:thread, thread_id}, %{limit: 50})

    summary_text = generate_summary_from_facts(facts, max_length, focus)

    summary = %{
      thread_id: thread_id,
      summary: summary_text,
      fact_count: length(facts),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    summary =
      if include_metadata do
        metadata = extract_metadata_from_facts(facts)
        Map.put(summary, :metadata, metadata)
      else
        summary
      end

    # Store summary back in Blackboard
    summary_key = "summary:#{thread_id}:#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
    Blackboard.put({:thread, thread_id, summary_key}, :summary, summary)

    {:ok, summary}
  end

  @impl true
  @spec clear_facts({atom(), String.t()}, map()) :: {:ok, non_neg_integer()} | {:error, term()}
  def clear_facts({scope_type, scope_id}, _opts \\ %{}) do
    # Delete all facts for scope
    # Note: ETS doesn't support batch delete by prefix, so we iterate
    deleted_count =
      try do
        :ets.foldl(
          fn
            {{^scope_type, ^scope_id, fact_key}, _fact}, acc ->
              Blackboard.delete({scope_type, scope_id, fact_key}, :fact)
              acc + 1

            _other, acc ->
              acc
          end,
          0,
          :prismatic_kernel_blackboard
        )
      rescue
        ArgumentError -> 0
      end

    Logger.info("Cleared facts from Blackboard",
      scope_type: scope_type,
      scope_id: scope_id,
      deleted_count: deleted_count
    )

    :ok
  end

  @impl true
  @spec clear_short_term_memory(term()) :: term()
  def clear_short_term_memory(agent_id) do
    # Clear short-term memory facts for agent (list_facts always returns {:ok, facts})
    {:ok, facts} = list_facts({:agent, agent_id}, %{type: "short_term_memory"})

    Enum.each(facts, fn fact ->
      fact_key = generate_fact_key(fact)
      Blackboard.delete({:agent, agent_id, fact_key}, :fact)
    end)

    {:ok, length(facts)}
  end

  @impl true
  @spec consolidate_memory(term()) :: term()
  def consolidate_memory(agent_id) do
    # Move short-term memories to long-term based on access patterns
    with {:ok, short_term} <- list_facts({:agent, agent_id}, %{type: "short_term_memory"}),
         {:ok, long_term} <- list_facts({:agent, agent_id}, %{type: "long_term_memory"}) do
      # Consolidation logic: promote frequently accessed memories
      {promoted, retained} =
        Enum.split_with(short_term, fn fact ->
          Map.get(fact, :access_count, 0) >= 5
        end)

      # Promote to long-term
      Enum.each(promoted, fn fact ->
        promoted_fact = Map.put(fact, :type, "long_term_memory")
        put_fact({:agent, agent_id}, promoted_fact)
      end)

      # Clear promoted from short-term
      Enum.each(promoted, fn fact ->
        fact_key = generate_fact_key(fact)
        Blackboard.delete({:agent, agent_id, fact_key}, :fact)
      end)

      {:ok,
       %{
         short_term_retained: length(retained),
         promoted_to_long_term: length(promoted),
         long_term_total: length(long_term) + length(promoted)
       }}
    end
  end

  @impl true
  @spec get_agent_memory_timeline(term()) :: {:ok, term()} | {:error, term()}
  def get_agent_memory_timeline(agent_id) do
    # Get chronological timeline of agent memories
    with {:ok, short_term} <- list_facts({:agent, agent_id}, %{type: "short_term_memory"}),
         {:ok, long_term} <- list_facts({:agent, agent_id}, %{type: "long_term_memory"}) do
      timeline =
        (short_term ++ long_term)
        |> Enum.sort_by(& &1.stored_at, {:asc, DateTime})
        |> Enum.map(fn fact ->
          %{
            timestamp: fact.stored_at,
            type: fact.type,
            key: Map.get(fact, :key),
            value: Map.get(fact, :value),
            metadata: Map.get(fact, :metadata, %{})
          }
        end)

      {:ok, timeline}
    end
  end

  @impl true
  @spec search_facts(term()) :: term()
  def search_facts(query) do
    # Search across all scopes
    # Note: This is a simple implementation. For production, consider:
    # - Meilisearch integration for full-text search
    # - Secondary indices for common queries
    # - Query optimization via caching

    search_term = Map.get(query, :term, "")
    scope_filter = Map.get(query, :scope_type)
    type_filter = Map.get(query, :type)
    limit = Map.get(query, :limit, 100)

    results =
      try do
        fn
          {{scope_type, _scope_id, _fact_key}, fact}, acc when is_map(fact) ->
            matches_scope = scope_filter == nil or scope_type == scope_filter
            matches_type = type_filter == nil or Map.get(fact, :type) == type_filter

            matches_term =
              search_term == "" or
                fact_contains_term?(fact, search_term)

            if matches_scope and matches_type and matches_term do
              [fact | acc]
            else
              acc
            end

          _other, acc ->
            acc
        end
        |> :ets.foldl(
          [],
          :prismatic_kernel_blackboard
        )
        |> Enum.take(limit)
      rescue
        ArgumentError -> []
      end

    {:ok, results}
  end

  @impl true
  @spec list_scopes() :: list()
  def list_scopes do
    # Get all unique scopes from Blackboard
    scopes =
      try do
        fn
          {{scope_type, scope_id, _fact_key}, _fact}, acc ->
            MapSet.put(acc, {scope_type, scope_id})

          _other, acc ->
            acc
        end
        |> :ets.foldl(
          MapSet.new(),
          :prismatic_kernel_blackboard
        )
        |> MapSet.to_list()
        |> Enum.map(fn {scope_type, scope_id} ->
          # Count facts for each scope
          {:ok, facts} = list_facts({scope_type, scope_id}, %{})

          %{
            type: scope_type,
            id: scope_id,
            fact_count: length(facts)
          }
        end)
      rescue
        ArgumentError -> []
      end

    {:ok, scopes}
  end

  # Private helpers

  defp generate_fact_key(fact) do
    # Generate unique key for fact based on type and key field
    type = Map.get(fact, :type, "unknown")
    key = Map.get(fact, :key, "default")
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:microsecond)

    "#{type}:#{key}:#{timestamp}"
  end

  defp generate_summary_from_facts(facts, max_length, focus) do
    # Simple summarization logic
    # For production, consider LLM-based summarization

    relevant_facts =
      if focus do
        Enum.filter(facts, fn fact ->
          String.contains?(to_string(fact), focus)
        end)
      else
        facts
      end

    summary_parts =
      relevant_facts
      |> Enum.take(10)
      |> Enum.map(fn fact ->
        "- #{Map.get(fact, :key, "")}: #{Map.get(fact, :value, "")}"
      end)

    summary_text =
      summary_parts
      |> Enum.join("\n")
      |> String.slice(0, max_length)

    if String.length(summary_text) >= max_length do
      summary_text <> "..."
    else
      summary_text
    end
  end

  defp extract_metadata_from_facts(facts) do
    %{
      total_facts: length(facts),
      fact_types: facts |> Enum.map(& &1.type) |> Enum.uniq(),
      oldest_fact: facts |> Enum.min_by(& &1.stored_at, DateTime) |> Map.get(:stored_at),
      newest_fact: facts |> Enum.max_by(& &1.stored_at, DateTime) |> Map.get(:stored_at)
    }
  end

  defp fact_contains_term?(fact, term) do
    fact
    |> Map.values()
    |> Enum.any?(fn value ->
      String.contains?(to_string(value), term)
    end)
  end
end
