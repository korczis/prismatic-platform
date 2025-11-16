defmodule Prismatic.ADR.MCPIntegration do
  @moduledoc """
  MCP Blackboard integration for ADR intelligence sharing
  across multiple Claude Code instances.

  ## Purpose

  Enable real-time ADR intelligence distribution across concurrent
  Claude Code sessions for:
  - Multi-instance development coordination
  - Pattern sharing and reuse
  - Propagation coordination
  - Impact prediction aggregation

  ## Usage

      # Publish an ADR to Blackboard
      Prismatic.ADR.MCPIntegration.publish_adr(adr)

      # Publish a mined pattern
      Prismatic.ADR.MCPIntegration.publish_pattern(pattern)

      # Query relevant ADRs for current context
      Prismatic.ADR.MCPIntegration.query_relevant_adrs(%{category: :security})

      # Query patterns by category
      Prismatic.ADR.MCPIntegration.query_patterns(:storage)

  ## Namespace Structure

  All ADR data in MCP Blackboard uses `adr:` namespace:

  - `adr:{number}` - Complete ADR data
  - `adr:patterns:{id}` - Mined patterns
  - `adr:propagation:{adr_id}:{domain}` - Propagation status
  - `adr:search:{query_hash}` - Cached search results
  """

  require Logger

  alias Prismatic.ADR
  alias Prismatic.ADR.ADR
  alias Prismatic.MCP.Blackboard

  @adr_namespace "adr"
  @ttl_hours 24

  ## Public API - Publishing

  @doc """
  Publishes a complete ADR to MCP Blackboard with extracted
  patterns, propagations, and impacts.
  """
  @spec publish_adr(term()) :: term()
  def publish_adr(%ADR{} = adr) do
    key = "#{@adr_namespace}:#{adr.number}"

    data = %{
      adr: serialize_adr(adr),
      patterns: extract_patterns(adr),
      propagations: get_propagations(adr),
      impacts: get_impacts(adr),
      metadata: %{
        published_at: DateTime.utc_now(),
        ttl_hours: @ttl_hours
      }
    }

    # Using frame-based MCP Blackboard API: Blackboard.put(frame, key, value, opts)
    case Blackboard.put("adr", "adr:#{adr.number}", data, ttl: @ttl_hours * 3600) do
      {:ok, _} ->
        Logger.info("[ADR MCP] Published ADR-#{adr.number} to blackboard")
        {:ok, key}

      {:error, reason} ->
        Logger.error("[ADR MCP] Failed to publish ADR-#{adr.number}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Publishes a mined pattern to MCP Blackboard for sharing
  across Claude instances.
  """
  @spec publish_pattern(term()) :: term()
  def publish_pattern(pattern) do
    pattern_id = generate_pattern_id(pattern)
    key = "#{@adr_namespace}:patterns:#{pattern_id}"

    data = %{
      pattern: pattern,
      success_rate: Map.get(pattern, :success_rate, 0.0),
      examples: Map.get(pattern, :example_adrs, []),
      pitfalls: Map.get(pattern, :common_pitfalls, []),
      metadata: %{
        published_at: DateTime.utc_now(),
        ttl_hours: @ttl_hours
      }
    }

    # Using frame-based MCP Blackboard API
    case Blackboard.put("adr", key, data, ttl: @ttl_hours * 3600) do
      {:ok, _} ->
        Logger.info("[ADR MCP] Published pattern #{pattern_id} to blackboard")
        {:ok, key}

      {:error, reason} ->
        Logger.error("[ADR MCP] Failed to publish pattern: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Publishes propagation status for ADR to specific domain.
  """
  @spec publish_propagation(term(), term(), term()) :: term()
  def publish_propagation(adr_id, domain, adaptation) do
    key = "#{@adr_namespace}:propagation:#{adr_id}:#{domain}"

    data = %{
      adr_id: adr_id,
      domain: domain,
      adaptation: adaptation,
      status: :pending,
      metadata: %{
        published_at: DateTime.utc_now(),
        ttl_hours: @ttl_hours
      }
    }

    # Using frame-based MCP Blackboard API
    case Blackboard.put("adr", key, data, ttl: @ttl_hours * 3600) do
      {:ok, _} ->
        Logger.info("[ADR MCP] Published propagation #{adr_id} → #{domain} to blackboard")
        {:ok, key}

      {:error, reason} ->
        Logger.error("[ADR MCP] Failed to publish propagation: #{inspect(reason)}")
        {:error, reason}
    end
  end

  ## Public API - Querying

  @doc """
  Queries MCP Blackboard for ADRs relevant to the given context.

  Context can include:
  - `:category` - Filter by category
  - `:impact` - Filter by impact level
  - `:status` - Filter by status
  - `:modules` - Filter by affected modules
  - `:keywords` - Text search

  Returns up to 10 most relevant ADRs sorted by relevance score.
  """
  @spec query_relevant_adrs(term()) :: term()
  def query_relevant_adrs(context) do
    Logger.info("[MCP] Querying relevant ADRs for context: #{inspect(context)}")

    # Check cache first
    cache_key = "#{@adr_namespace}:search:#{hash_context(context)}"

    # Using frame-based MCP Blackboard API
    case Blackboard.get("adr", cache_key) do
      {:ok, %{value: cached_results}} ->
        if fresh?(cached_results) do
          Logger.info("[ADR MCP] Cache hit for query")
          {:ok, Map.get(cached_results, :adrs, [])}
        else
          perform_search(context, cache_key)
        end

      {:error, :not_found} ->
        perform_search(context, cache_key)
    end
  end

  @doc """
  Queries patterns by category from MCP Blackboard.
  """
  @spec query_patterns(term()) :: term()
  def query_patterns(category) do
    Logger.info("[MCP] Querying patterns for category: #{category}")

    # Query patterns using MCP Blackboard with server-side filtering
    # Pattern entries are stored as "patterns:{id}" in the "adr" frame
    case Blackboard.query("adr") do
      {:ok, entries} ->
        patterns =
          entries
          |> Enum.filter(fn {key, _value} ->
            String.starts_with?(key, "#{@adr_namespace}:patterns:")
          end)
          |> Enum.map(fn {_key, value} -> value end)
          |> Enum.reject(&is_nil/1)
          |> Enum.filter(&pattern_matches_category?(&1, category))
          |> Enum.map(&Map.get(&1, :pattern))
          |> Enum.reject(&is_nil/1)

        Logger.info("[ADR MCP] Found #{length(patterns)} patterns for category #{category}")
        {:ok, patterns}

      {:error, reason} ->
        Logger.error("[ADR MCP] Failed to query patterns: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Gets all propagation statuses for a specific ADR.
  """
  @spec get_adr_propagations(term()) :: {:ok, term()} | {:error, term()}
  def get_adr_propagations(adr_id) do
    # Query propagations using MCP Blackboard with server-side filtering
    # Propagation entries are stored as "propagation:{adr_id}:{domain}" in the "adr" frame
    prefix = "#{@adr_namespace}:propagation:#{adr_id}:"

    case Blackboard.query("adr") do
      {:ok, entries} ->
        propagations =
          entries
          |> Enum.filter(fn {key, _value} -> String.starts_with?(key, prefix) end)
          |> Enum.map(fn {key, value} ->
            # Extract domain from key
            domain = key |> String.replace_prefix(prefix, "")

            Map.merge(value, %{
              key: key,
              domain: domain
            })
          end)
          |> Enum.reject(&is_nil/1)

        Logger.info("[ADR MCP] Found #{length(propagations)} propagations for ADR #{adr_id}")
        {:ok, propagations}

      {:error, reason} ->
        Logger.error("[ADR MCP] Failed to get propagations: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Subscribes to ADR changes for real-time updates.
  """
  @spec subscribe_to_changes() :: term()
  def subscribe_to_changes do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "adr:changes")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "adr:propagation")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "adr:patterns")
  end

  ## Private Functions - Serialization

  defp serialize_adr(adr) do
    %{
      id: adr.id,
      number: adr.number,
      title: adr.title,
      status: adr.status,
      category: adr.category,
      impact: adr.impact,
      summary: adr.summary,
      context: adr.context,
      problem_statement: adr.problem_statement,
      alternatives: adr.alternatives,
      decision: adr.decision,
      consequences: adr.consequences,
      modules: adr.modules || [],
      agent_ids: adr.agent_ids || [],
      command_ids: adr.command_ids || [],
      related_adrs: adr.related_adrs || [],
      tags: adr.tags || [],
      metadata: adr.metadata || %{},
      inserted_at: DateTime.to_iso8601(adr.inserted_at),
      updated_at: DateTime.to_iso8601(adr.updated_at)
    }
  end

  defp extract_patterns(adr) do
    # Extract simple patterns from ADR content
    # More sophisticated extraction in PatternMiner

    initial_patterns = []

    # Category pattern
    patterns =
      if adr.category do
        [
          %{
            type: :category,
            value: adr.category,
            context: adr.summary
          }
          | initial_patterns
        ]
      else
        initial_patterns
      end

    # Decision pattern (if available)
    patterns =
      if Map.has_key?(adr, :decision) && adr.decision do
        [
          %{
            type: :decision,
            value: String.slice(adr.decision, 0..200),
            full_text: adr.decision
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp get_propagations(adr) do
    metadata = adr.metadata || %{}
    Map.get(metadata, "propagation", %{})
  end

  defp get_impacts(adr) do
    # Get decision impact snapshots using ADR context module
    # ADR is aliased to Prismatic.ADR (context module)
    case Prismatic.ADR.list_impact_snapshots(adr.id) do
      [] ->
        []

      impacts ->
        Enum.map(impacts, fn impact ->
          %{
            metric: impact.metric_name,
            baseline: impact.baseline_value,
            current: impact.current_value,
            delta: impact.delta_value,
            impact_type: impact.impact_type,
            measured_at: impact.measured_at
          }
        end)
    end
  end

  ## Private Functions - Search

  defp perform_search(context, cache_key) do
    # Efficient ADR search using MCP Blackboard query with relevance scoring
    # Query all ADR entries (keys like "adr:{number}") and score by relevance
    case Blackboard.query("adr") do
      {:ok, entries} ->
        # Filter to only ADR entries (not patterns, propagations, or search cache)
        adr_prefix = "#{@adr_namespace}:"

        adrs =
          entries
          |> Enum.filter(fn {key, _value} ->
            # Match "adr:{number}" but not "adr:patterns:{id}" or "adr:propagation:{...}"
            String.starts_with?(key, adr_prefix) &&
              !String.contains?(key, ":patterns:") &&
              !String.contains?(key, ":propagation:") &&
              !String.contains?(key, ":search:")
          end)
          |> Enum.map(fn {_key, value} -> value end)
          |> Enum.reject(&is_nil/1)
          |> Enum.map(fn data -> {data, calculate_relevance(data, context)} end)
          |> Enum.filter(fn {_data, score} -> score > 0.3 end)
          |> Enum.sort_by(fn {_data, score} -> score end, :desc)
          |> Enum.take(10)
          |> Enum.map(fn {data, score} ->
            Map.get(data, :adr)
            |> Map.put(:relevance_score, score)
          end)
          |> Enum.reject(&is_nil/1)

        Logger.info("[ADR MCP] Found #{length(adrs)} relevant ADRs for context")

        # Cache results for faster subsequent queries
        cache_data = %{
          adrs: adrs,
          cached_at: DateTime.utc_now(),
          context: context,
          result_count: length(adrs)
        }

        Blackboard.put("adr", cache_key, cache_data, ttl: @ttl_hours * 3600)

        {:ok, adrs}

      {:error, reason} ->
        Logger.error("[ADR MCP] Search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # NOTE: These functions are currently unused but will be needed for future MCP integration features
  # defp read_adr(key) do
  #   case Blackboard.get("adr", key) do
  #     {:ok, %{value: data}} -> data
  #     {:error, _} -> nil
  #   end
  # end

  # defp read_pattern(key) do
  #   case Blackboard.get("adr", key) do
  #     {:ok, %{value: data}} -> Map.get(data, :pattern)
  #     {:error, _} -> nil
  #   end
  # end

  # defp read_propagation(key) do
  #   case Blackboard.get("adr", key) do
  #     {:ok, %{value: data}} -> data
  #     {:error, _} -> nil
  #   end
  # end

  defp calculate_relevance(data, context) do
    adr = data.adr
    scores = []

    # Category match (40% weight)
    scores =
      if category = context[:category] do
        score = if adr.category == category, do: 0.4, else: 0.0
        [score | scores]
      else
        scores
      end

    # Impact match (20% weight)
    scores =
      if impact = context[:impact] do
        score = if adr.impact == impact, do: 0.2, else: 0.0
        [score | scores]
      else
        scores
      end

    # Status match (10% weight)
    scores =
      if status = context[:status] do
        score = if adr.status == status, do: 0.1, else: 0.0
        [score | scores]
      else
        scores
      end

    # Module overlap (20% weight)
    scores =
      if modules = context[:modules] do
        adr_modules = MapSet.new(adr.modules || [])
        context_modules = MapSet.new(modules)
        overlap = MapSet.intersection(adr_modules, context_modules) |> MapSet.size()
        total = MapSet.size(context_modules)

        score = if total > 0, do: overlap / total * 0.2, else: 0.0
        [score | scores]
      else
        scores
      end

    # Keyword match (10% weight)
    scores =
      if keywords = context[:keywords] do
        text = "#{adr.title} #{adr.summary || ""}"
        matches = Enum.count(keywords, &String.contains?(text, &1))
        score = matches / max(length(keywords), 1) * 0.1
        [score | scores]
      else
        scores
      end

    Enum.sum(scores)
  end

  defp pattern_matches_category?(pattern_data, category) do
    pattern = pattern_data.pattern

    cond do
      is_map(pattern) && Map.get(pattern, :category) == category ->
        true

      is_map(pattern) && Map.get(pattern, :type) == :category &&
          Map.get(pattern, :value) == category ->
        true

      true ->
        false
    end
  end

  ## Private Functions - Utilities

  defp fresh?(cached_data) do
    cached_at = Map.get(cached_data, :cached_at)

    if cached_at do
      age_hours = DateTime.diff(DateTime.utc_now(), cached_at, :hour)
      age_hours < @ttl_hours
    else
      false
    end
  end

  defp hash_context(context) do
    context
    |> Enum.sort()
    |> :erlang.term_to_binary()
    |> :erlang.md5()
    |> Base.encode16(case: :lower)
  end

  defp generate_pattern_id(pattern) do
    pattern
    |> inspect()
    |> :erlang.md5()
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)
  end
end
