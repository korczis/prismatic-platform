defmodule Prismatic.Mycelium.AdaptivePatternWeighting do
  @moduledoc """
  Adaptive pattern weighting system that integrates with PatternEncoder.

  Provides real-time weight adjustments for patterns based on learning outcomes
  from PatternLearningEngine. Integrates seamlessly with existing PatternEncoder
  to influence pattern generation and propagation decisions.

  ## Architecture

  ```
  PatternEncoder.encode_pattern/1
        ↓
  AdaptivePatternWeighting.apply_learned_weights/2
        ↓
  Enhanced Pattern with Dynamic Weights
        ↓
  PatternStreamingPropagator.propagate/2
  ```

  ## Features

  - **Dynamic Weight Application**: Real-time weight adjustment during encoding
  - **Context-Aware**: Weights adjusted based on domain, agent, and context
  - **Performance Optimized**: Minimal latency impact on pattern encoding
  - **Fallback Support**: Graceful degradation when learning engine unavailable
  - **Cache-Enabled**: ETS-based caching for high-frequency access

  ## Integration Points

  - `PatternEncoder`: Weight application during pattern encoding
  - `PatternLearningEngine`: Weight retrieval and learning data access
  - `PatternStreamingPropagator`: Enhanced patterns for propagation

  """

  require Logger

  alias Prismatic.Mycelium.PatternLearningEngine
  alias PrismaticCore.Utils.EtsInfo

  # Cache table for frequently accessed weights
  @weight_cache_table :adaptive_weight_cache
  # 5 minutes
  @cache_ttl_seconds 300

  @doc """
  Initialize the adaptive weighting system.

  Creates ETS cache table and sets up monitoring.
  """
  @spec init() :: :ok
  def init do
    case :ets.whereis(@weight_cache_table) do
      :undefined ->
        :ets.new(@weight_cache_table, [:set, :named_table, :public, read_concurrency: true])
        Logger.info("[AdaptivePatternWeighting] Initialized weight cache")

      _ ->
        Logger.debug("[AdaptivePatternWeighting] Weight cache already exists")
    end

    :ok
  end

  @doc """
  Apply learned weights to a pattern during encoding process.

  This function is designed to be called from PatternEncoder.encode_pattern/1
  to enhance patterns with adaptive weights based on historical performance.

  ## Parameters

    * `raw_pattern_data` - Raw agent success data before encoding
    * `encoded_pattern` - Pattern after initial encoding
    * `opts` - Options for weight application

  ## Options

    * `:use_cache` - Use cached weights (default: true)
    * `:fallback_weight` - Default weight when learning data unavailable (default: 0.5)
    * `:weight_influence` - How much weights influence the pattern (0.0-1.0, default: 0.8)

  ## Examples

      raw_data = %{domain: :osint, agent_id: "test-agent", ...}
      {:ok, base_pattern} = PatternEncoder.encode_pattern(raw_data)

      {:ok, enhanced_pattern} = AdaptivePatternWeighting.apply_learned_weights(
        raw_data,
        base_pattern,
        use_cache: true,
        weight_influence: 0.9
      )

  ## Returns

      {:ok, enhanced_pattern} | {:error, reason}

  """
  @spec apply_learned_weights(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_learned_weights(raw_pattern_data, encoded_pattern, opts \\ []) do
    use_cache = Keyword.get(opts, :use_cache, true)
    fallback_weight = Keyword.get(opts, :fallback_weight, 0.5)
    weight_influence = Keyword.get(opts, :weight_influence, 0.8)

    # Extract pattern identification
    domain = Map.get(raw_pattern_data, :domain)
    agent_id = Map.get(raw_pattern_data, :agent_id)
    pattern_fingerprint = Map.get(encoded_pattern, :fingerprint)

    # Get learned weight for this pattern
    learned_weight =
      get_pattern_learned_weight(
        pattern_fingerprint,
        domain,
        agent_id,
        use_cache,
        fallback_weight
      )

    # Apply weight to the encoded pattern
    enhanced_pattern =
      enhance_pattern_with_weight(
        encoded_pattern,
        raw_pattern_data,
        learned_weight,
        weight_influence
      )

    {:ok, enhanced_pattern}
  rescue
    error ->
      Logger.error("[AdaptivePatternWeighting] Weight application failed: #{inspect(error)}")
      {:error, {:weight_application_failed, error}}
  end

  @doc """
  Get the current learned weight for a specific pattern.

  ## Parameters

    * `pattern_fingerprint` - Unique pattern identifier
    * `domain` - Pattern domain
    * `agent_id` - Agent that generated the pattern (optional)
    * `use_cache` - Whether to use cached weights

  ## Examples

      weight = AdaptivePatternWeighting.get_pattern_weight("pattern-123", :osint, "agent-1")
      # => 0.85

  """
  @spec get_pattern_weight(String.t(), atom(), String.t() | nil, boolean()) :: float()
  def get_pattern_weight(pattern_fingerprint, domain, agent_id \\ nil, use_cache \\ true) do
    get_pattern_learned_weight(pattern_fingerprint, domain, agent_id, use_cache, 0.5)
  end

  @doc """
  Bulk apply weights to multiple patterns (batch operation).

  More efficient than applying weights individually for large batches.

  ## Examples

      patterns = [
        {raw_data1, encoded_pattern1},
        {raw_data2, encoded_pattern2},
        ...
      ]

      {:ok, enhanced_patterns} = AdaptivePatternWeighting.apply_bulk_weights(patterns)

  """
  @spec apply_bulk_weights([{map(), map()}], keyword()) :: {:ok, [map()]} | {:error, term()}
  def apply_bulk_weights(pattern_pairs, opts \\ []) do
    # Pre-fetch weights for all patterns to minimize GenServer calls
    weight_requests = extract_weight_requests(pattern_pairs)
    weight_cache = prefetch_weights(weight_requests, opts)

    # Apply weights using cached data
    enhanced_patterns =
      Enum.map(pattern_pairs, fn {raw_data, encoded_pattern} ->
        apply_cached_weight(raw_data, encoded_pattern, weight_cache, opts)
      end)

    {:ok, enhanced_patterns}
  rescue
    error ->
      Logger.error("[AdaptivePatternWeighting] Bulk weight application failed: #{inspect(error)}")

      {:error, {:bulk_weight_application_failed, error}}
  end

  @doc """
  Get weight statistics for monitoring and debugging.

  ## Examples

      stats = AdaptivePatternWeighting.get_weight_stats()
      # => %{
      #   cached_weights: 1250,
      #   cache_hits: 8500,
      #   cache_misses: 1500,
      #   average_weight: 0.73,
      #   weight_distribution: %{...}
      # }

  """
  @spec get_weight_stats() :: map()
  def get_weight_stats do
    # One read decides both "does the cache exist" and its size, so a table
    # deleted between a whereis/1 check and the size read cannot surface as
    # cached_weights: :undefined.
    case EtsInfo.size(@weight_cache_table) do
      {:error, :no_table} ->
        %{error: "Weight cache not initialized"}

      {:ok, cache_size} ->
        weight_entries =
          :ets.foldl(
            fn
              {_key, %{weight: weight}}, acc -> [weight | acc]
              _, acc -> acc
            end,
            [],
            @weight_cache_table
          )

        average_weight =
          case weight_entries do
            [] ->
              0.0

            weights ->
              weight_count = Enum.count(weights)
              Enum.sum(weights) / weight_count
          end

        %{
          cached_weights: cache_size,
          average_weight: average_weight,
          weight_distribution: calculate_weight_distribution(weight_entries),
          cache_table_info: :ets.info(@weight_cache_table)
        }
    end
  end

  @doc """
  Clear the weight cache.

  Useful for testing or when forcing fresh weight retrieval.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    case :ets.whereis(@weight_cache_table) do
      :undefined -> :ok
      _ -> :ets.delete_all_objects(@weight_cache_table)
    end

    Logger.info("[AdaptivePatternWeighting] Weight cache cleared")
    :ok
  end

  # Private helper functions

  @spec get_pattern_learned_weight(String.t(), atom(), String.t() | nil, boolean(), float()) ::
          float()
  defp get_pattern_learned_weight(
         pattern_fingerprint,
         domain,
         _agent_id,
         use_cache,
         fallback_weight
       ) do
    cache_key = {pattern_fingerprint, domain}

    # Check cache first if enabled
    if use_cache do
      case get_cached_weight(cache_key) do
        {:hit, weight} ->
          weight

        :miss ->
          # Fetch from learning engine and cache
          weight = fetch_and_cache_weight(pattern_fingerprint, domain, fallback_weight)
          weight
      end
    else
      # Direct fetch without caching
      fetch_weight_from_learning_engine(pattern_fingerprint, domain, fallback_weight)
    end
  end

  @spec get_cached_weight(term()) :: {:hit, float()} | :miss
  defp get_cached_weight(cache_key) do
    case :ets.lookup(@weight_cache_table, cache_key) do
      [{^cache_key, %{weight: weight, cached_at: cached_at}}] ->
        # Check if cache entry is still valid
        if cache_entry_valid?(cached_at) do
          {:hit, weight}
        else
          # Cache expired
          :ets.delete(@weight_cache_table, cache_key)
          :miss
        end

      [] ->
        :miss
    end
  end

  @spec cache_entry_valid?(DateTime.t()) :: boolean()
  defp cache_entry_valid?(cached_at) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    DateTime.diff(now, cached_at, :second) < @cache_ttl_seconds
  end

  @spec fetch_and_cache_weight(String.t(), atom(), float()) :: float()
  defp fetch_and_cache_weight(pattern_fingerprint, domain, fallback_weight) do
    weight = fetch_weight_from_learning_engine(pattern_fingerprint, domain, fallback_weight)

    # Cache the weight
    cache_key = {pattern_fingerprint, domain}

    cache_entry = %{
      weight: weight,
      cached_at: DateTime.utc_now() |> DateTime.truncate(:second),
      domain: domain,
      pattern_fingerprint: pattern_fingerprint
    }

    :ets.insert(@weight_cache_table, {cache_key, cache_entry})

    weight
  end

  @spec fetch_weight_from_learning_engine(String.t(), atom(), float()) :: float()
  defp fetch_weight_from_learning_engine(pattern_fingerprint, domain, fallback_weight) do
    # Get weights for the domain from PatternLearningEngine
    domain_weights = PatternLearningEngine.get_pattern_weights(domain)

    # Look up specific pattern weight
    case Map.get(domain_weights, pattern_fingerprint) do
      nil ->
        Logger.debug(
          "[AdaptivePatternWeighting] No weight found for #{pattern_fingerprint}, using fallback: #{fallback_weight}"
        )

        fallback_weight

      weight when is_number(weight) ->
        Logger.debug(
          "[AdaptivePatternWeighting] Retrieved weight for #{pattern_fingerprint}: #{weight}"
        )

        weight

      _ ->
        Logger.warning(
          "[AdaptivePatternWeighting] Invalid weight for #{pattern_fingerprint}, using fallback"
        )

        fallback_weight
    end
  rescue
    error ->
      Logger.error(
        "[AdaptivePatternWeighting] Failed to fetch weight from learning engine: #{inspect(error)}"
      )

      fallback_weight
  catch
    :exit, _ ->
      Logger.warning(
        "[AdaptivePatternWeighting] Learning engine not available, using fallback weight"
      )

      fallback_weight
  end

  @spec enhance_pattern_with_weight(map(), map(), float(), float()) :: map()
  defp enhance_pattern_with_weight(
         encoded_pattern,
         _raw_pattern_data,
         learned_weight,
         weight_influence
       ) do
    # Calculate effective weight considering influence factor
    current_weight = Map.get(encoded_pattern, :weight, 0.5)

    effective_weight =
      current_weight * (1.0 - weight_influence) + learned_weight * weight_influence

    # Calculate confidence adjustment based on learning weight
    confidence_adjustment = calculate_confidence_adjustment(learned_weight, weight_influence)
    current_confidence = get_in(encoded_pattern, [:success_metrics, :accuracy]) || 0.5
    adjusted_confidence = min(1.0, current_confidence * confidence_adjustment)

    # Calculate priority adjustment
    priority_adjustment = calculate_priority_adjustment(learned_weight)

    # Build enhanced metadata
    enhanced_metadata = %{
      adaptive_weight_applied: true,
      learned_weight: learned_weight,
      original_weight: current_weight,
      effective_weight: effective_weight,
      weight_influence: weight_influence,
      confidence_adjustment: confidence_adjustment,
      priority_adjustment: priority_adjustment,
      enhanced_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Apply enhancements to the pattern
    encoded_pattern
    |> Map.put(:weight, effective_weight)
    |> put_in([:success_metrics, :accuracy], adjusted_confidence)
    |> Map.put(
      :priority,
      Map.get(encoded_pattern, :priority, :normal) |> adjust_priority(priority_adjustment)
    )
    |> Map.update(:metadata, enhanced_metadata, &Map.merge(&1, enhanced_metadata))
  end

  @spec calculate_confidence_adjustment(float(), float()) :: float()
  defp calculate_confidence_adjustment(learned_weight, weight_influence) do
    # Higher learned weights increase confidence, lower weights decrease it
    # Range: 0.8 to 1.2
    base_adjustment = 0.8 + learned_weight * 0.4
    1.0 + (base_adjustment - 1.0) * weight_influence
  end

  @spec calculate_priority_adjustment(float()) :: float()
  defp calculate_priority_adjustment(learned_weight) do
    # Convert weight to priority adjustment
    cond do
      # High priority boost
      learned_weight >= 0.8 -> 1.2
      # No change
      learned_weight >= 0.6 -> 1.0
      # Slight priority reduction
      learned_weight >= 0.4 -> 0.9
      # Lower priority
      true -> 0.8
    end
  end

  @spec adjust_priority(atom(), float()) :: atom()
  defp adjust_priority(current_priority, adjustment) do
    priority_values = %{low: 1, normal: 2, high: 3, critical: 4}
    reverse_priority = %{1 => :low, 2 => :normal, 3 => :high, 4 => :critical}

    current_value = Map.get(priority_values, current_priority, 2)
    adjusted_value = round(current_value * adjustment)
    clamped_value = max(1, min(4, adjusted_value))

    Map.get(reverse_priority, clamped_value, :normal)
  end

  # Bulk operation helpers

  @spec extract_weight_requests([{map(), map()}]) :: [map()]
  defp extract_weight_requests(pattern_pairs) do
    Enum.map(pattern_pairs, fn {raw_data, encoded_pattern} ->
      %{
        pattern_fingerprint: Map.get(encoded_pattern, :fingerprint),
        domain: Map.get(raw_data, :domain),
        agent_id: Map.get(raw_data, :agent_id)
      }
    end)
  end

  @spec prefetch_weights([map()], keyword()) :: map()
  defp prefetch_weights(weight_requests, opts) do
    fallback_weight = Keyword.get(opts, :fallback_weight, 0.5)

    # Group requests by domain for efficient batch fetching
    domain_groups = Enum.group_by(weight_requests, & &1.domain)

    # Fetch weights for each domain. This used to call
    # fetch_weight_from_learning_engine/3, which answers one float, and then
    # Map.get/3 on that float raised BadMapError: every bulk call failed.
    Enum.reduce(domain_groups, %{}, fn {domain, requests}, acc ->
      domain_weights = fetch_domain_weights(domain)

      # Create cache entries for each request in this domain
      domain_cache =
        Enum.reduce(requests, %{}, fn request, domain_acc ->
          cache_key = {request.pattern_fingerprint, request.domain}
          weight = Map.get(domain_weights, request.pattern_fingerprint, fallback_weight)
          Map.put(domain_acc, cache_key, weight)
        end)

      Map.merge(acc, domain_cache)
    end)
  end

  # All learned weights of a domain, or %{} when the learning engine is not
  # running (every pattern then takes the fallback weight).
  @spec fetch_domain_weights(atom()) :: map()
  defp fetch_domain_weights(domain) do
    PatternLearningEngine.get_pattern_weights(domain)
  catch
    :exit, _reason ->
      Logger.warning(
        "[AdaptivePatternWeighting] Learning engine not available, using fallback weights"
      )

      %{}
  end

  @spec apply_cached_weight(map(), map(), map(), keyword()) :: map()
  defp apply_cached_weight(raw_data, encoded_pattern, weight_cache, opts) do
    pattern_fingerprint = Map.get(encoded_pattern, :fingerprint)
    domain = Map.get(raw_data, :domain)
    cache_key = {pattern_fingerprint, domain}

    fallback_weight = Keyword.get(opts, :fallback_weight, 0.5)
    weight_influence = Keyword.get(opts, :weight_influence, 0.8)

    learned_weight = Map.get(weight_cache, cache_key, fallback_weight)

    enhance_pattern_with_weight(encoded_pattern, raw_data, learned_weight, weight_influence)
  end

  @spec calculate_weight_distribution([float()]) :: map()
  defp calculate_weight_distribution([]), do: %{}

  defp calculate_weight_distribution(weights) do
    ranges = [
      {0.0, 0.2, :very_low},
      {0.2, 0.4, :low},
      {0.4, 0.6, :medium},
      {0.6, 0.8, :high},
      {0.8, 1.0, :very_high}
    ]

    distribution =
      Enum.reduce(ranges, %{}, fn {min_val, max_val, label}, acc ->
        count = Enum.count(weights, fn w -> w >= min_val and w < max_val end)
        Map.put(acc, label, count)
      end)

    # Handle edge case for exactly 1.0 weights
    exact_one_count = Enum.count(weights, &(&1 == 1.0))
    Map.update(distribution, :very_high, exact_one_count, &(&1 + exact_one_count))
  end
end
