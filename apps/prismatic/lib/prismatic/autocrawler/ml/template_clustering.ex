defmodule Prismatic.AutoCrawler.ML.TemplateClustering do
  @moduledoc """
  AutoCrawler Template Clustering - EXLA-powered duplicate detection and template learning.

  High-performance clustering system for template similarity detection using:
  - EXLA backend for efficient batch tensor operations
  - DOM structure-based template fingerprinting
  - Cosine similarity clustering for template grouping
  - Template evolution and pattern learning
  - Real-time duplicate detection for frontier deduplication

  ## Template Clustering Approach

  The system uses a multi-stage clustering approach:
  1. **Structure Fingerprinting** - DOM tree encoding into fixed-size vectors
  2. **Batch Embedding** - EXLA-optimized embedding generation
  3. **Similarity Clustering** - Cosine similarity with configurable thresholds
  4. **Template Learning** - Incremental template pattern evolution
  5. **Duplicate Detection** - Real-time template matching for new URLs

  ## Usage

      # Initialize template clustering
      {:ok, pid} = TemplateClustering.start_link([])

      # Add page to clustering analysis
      feature_vector = %{features: %{dom_structural: %{...}}}
      {:ok, result} = TemplateClustering.analyze_page(pid, feature_vector, url)
      # => {:ok, %{template_id: "tpl_abc123", is_duplicate: false, similarity: 0.92}}

      # Batch clustering for frontier deduplication
      pages = [feature_vector1, feature_vector2, ...]
      {:ok, results} = TemplateClustering.cluster_batch(pid, pages)

      # Get template statistics
      stats = TemplateClustering.get_template_stats(pid)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.TemplateClustering,
        similarity_threshold: 0.85,
        max_templates: 10_000,
        min_cluster_size: 3,
        embedding_dim: 128,
        batch_size: 64,
        update_interval: :timer.minutes(10)

  """

  use GenServer

  require Logger

  @typedoc "Template fingerprint vector"
  @type template_fingerprint :: Nx.t()

  @typedoc "Template cluster information"
  @type template_cluster :: %{
          template_id: String.t(),
          centroid: template_fingerprint(),
          pages: [String.t()],
          page_count: non_neg_integer(),
          creation_time: DateTime.t(),
          last_updated: DateTime.t(),
          avg_similarity: float(),
          domain_pattern: String.t() | nil
        }

  @typedoc "Clustering analysis result"
  @type clustering_result :: %{
          template_id: String.t(),
          is_duplicate: boolean(),
          similarity: float(),
          cluster_size: non_neg_integer(),
          confidence: float(),
          fingerprint: template_fingerprint()
        }

  @typedoc "Clustering state"
  @type state :: %{
          templates: %{String.t() => template_cluster()},
          embeddings: Nx.t(),
          template_ids: [String.t()],
          fingerprint_cache: :ets.tid(),
          config: map(),
          stats: %{
            total_pages_analyzed: non_neg_integer(),
            templates_created: non_neg_integer(),
            duplicates_detected: non_neg_integer(),
            avg_clustering_time_ms: float(),
            memory_usage_mb: float()
          }
        }

  # Default configuration
  @default_config %{
    similarity_threshold: 0.85,
    max_templates: 10_000,
    min_cluster_size: 3,
    embedding_dim: 128,
    batch_size: 64,
    update_interval: :timer.minutes(10)
  }

  # Structure features for fingerprinting
  @structure_features [
    :element_count,
    :unique_tag_count,
    :max_nesting_depth,
    :avg_nesting_depth,
    :link_count,
    :form_count,
    :image_count,
    :table_count,
    :list_count,
    :heading_count,
    :script_count,
    :style_count,
    :meta_count,
    :attribute_diversity,
    :id_attribute_count,
    :class_attribute_count
  ]

  # Reduced from embedding_dim for efficiency
  @fingerprint_size 64

  ## Public API

  @doc """
  Start the TemplateClustering GenServer.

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
  Analyze a single page for template clustering and duplicate detection.

  ## Parameters

    * `clustering` - TemplateClustering GenServer PID or name
    * `feature_vector` - Feature vector from Parser
    * `url` - URL for context and pattern analysis

  Returns `{:ok, clustering_result}` on success.
  """
  @spec analyze_page(GenServer.server(), map(), String.t()) ::
          {:ok, clustering_result()} | {:error, atom()}
  def analyze_page(clustering, feature_vector, url) do
    GenServer.call(clustering, {:analyze_page, feature_vector, url}, 5_000)
  end

  @doc """
  Perform batch clustering for multiple pages.
  """
  @spec cluster_batch(GenServer.server(), [{map(), String.t()}]) ::
          {:ok, [clustering_result()]} | {:error, atom()}
  def cluster_batch(clustering, page_data) do
    GenServer.call(clustering, {:cluster_batch, page_data}, 5_000)
  end

  @doc """
  Get template statistics and cluster information.
  """
  @spec get_template_stats(GenServer.server()) :: map()
  def get_template_stats(clustering) do
    GenServer.call(clustering, :get_template_stats, 5_000)
  end

  @doc """
  Get specific template cluster information.
  """
  @spec get_template_info(GenServer.server(), String.t()) ::
          {:ok, template_cluster()} | {:error, :not_found}
  def get_template_info(clustering, template_id) do
    GenServer.call(clustering, {:get_template_info, template_id}, 5_000)
  end

  @doc """
  Compact templates by merging similar clusters.
  """
  @spec compact_templates(GenServer.server()) :: :ok
  def compact_templates(clustering) do
    GenServer.cast(clustering, :compact_templates)
  end

  @doc """
  Clear all templates (reset clustering state).
  """
  @spec reset_clustering(GenServer.server()) :: :ok
  def reset_clustering(clustering) do
    GenServer.cast(clustering, :reset_clustering)
  end

  @doc """
  Check if a URL/HTML combination is a duplicate of an existing template.

  This is a convenience function that extracts features from HTML and checks
  for template similarity.

  ## Parameters

    * `clustering` - TemplateClustering GenServer PID or name
    * `url` - URL of the page
    * `html` - HTML content of the page

  Returns `{:ok, %{is_duplicate: boolean, similarity: float}}` on success.
  """
  @spec check_duplicate(GenServer.server(), String.t(), String.t()) ::
          {:ok, %{is_duplicate: boolean(), similarity: float()}} | {:error, atom()}
  def check_duplicate(clustering, url, html) do
    # Extract basic DOM features from HTML
    feature_vector = extract_dom_features(html)

    case analyze_page(clustering, feature_vector, url) do
      {:ok, result} ->
        {:ok,
         %{
           is_duplicate: result.is_duplicate,
           similarity: result.similarity,
           template_id: result.template_id,
           cluster_size: result.cluster_size,
           confidence: result.confidence
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  @spec extract_dom_features(String.t()) :: map()
  defp extract_dom_features(html) when is_binary(html) do
    # Basic DOM feature extraction without full parsing
    # This provides approximate structural features for clustering

    element_count = count_pattern(html, ~r/<[a-z][^>]*>/i)
    link_count = count_pattern(html, ~r/<a\s/i)
    form_count = count_pattern(html, ~r/<form\s/i)
    image_count = count_pattern(html, ~r/<img\s/i)
    table_count = count_pattern(html, ~r/<table\s/i)
    list_count = count_pattern(html, ~r/<[uo]l\s/i)
    heading_count = count_pattern(html, ~r/<h[1-6]\s/i)
    script_count = count_pattern(html, ~r/<script\s/i)
    style_count = count_pattern(html, ~r/<style\s/i)
    meta_count = count_pattern(html, ~r/<meta\s/i)

    # Approximate unique tags
    unique_tags =
      html
      |> String.downcase()
      |> then(&Regex.scan(~r/<([a-z][a-z0-9]*)\s/i, &1))
      |> Enum.map(fn [_, tag] -> tag end)
      |> Enum.uniq()
      |> Enum.count()

    # Approximate nesting depth by counting nested div/section tags
    max_depth = estimate_nesting_depth(html)

    # Text to HTML ratio
    text_length = html |> String.replace(~r/<[^>]+>/, "") |> String.length()

    text_to_html_ratio =
      if html != "", do: text_length / String.length(html), else: 0.0

    # ID and class attribute counts
    id_count = count_pattern(html, ~r/\sid\s*=/i)
    class_count = count_pattern(html, ~r/\sclass\s*=/i)

    # Attribute diversity (approximate)
    attr_diversity = min(1.0, (id_count + class_count) / max(element_count, 1) * 2)

    %{
      features: %{
        dom_structural: %{
          element_count: element_count,
          unique_tag_count: unique_tags,
          max_nesting_depth: max_depth,
          avg_nesting_depth: max_depth / 2,
          link_count: link_count,
          form_count: form_count,
          image_count: image_count,
          table_count: table_count,
          list_count: list_count,
          heading_count: heading_count,
          script_count: script_count,
          style_count: style_count,
          meta_count: meta_count,
          attribute_diversity: attr_diversity,
          id_attribute_count: id_count,
          class_attribute_count: class_count,
          text_to_html_ratio: text_to_html_ratio
        }
      }
    }
  end

  defp extract_dom_features(_), do: %{features: %{dom_structural: %{}}}

  @spec count_pattern(String.t(), Regex.t()) :: non_neg_integer()
  defp count_pattern(html, pattern) do
    case Regex.scan(pattern, html) do
      matches when is_list(matches) -> Enum.count(matches)
      _ -> 0
    end
  end

  @spec estimate_nesting_depth(String.t()) :: non_neg_integer()
  defp estimate_nesting_depth(html) do
    # Simple heuristic: count maximum consecutive opening tags
    html
    |> String.split(~r/<\/[a-z][^>]*>/i)
    |> Enum.map(fn chunk ->
      chunk
      |> then(&Regex.scan(~r/<[a-z][^>]*>/i, &1))
      |> Enum.count()
    end)
    |> Enum.max(fn -> 0 end)
    |> min(20)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create fingerprint cache
    cache =
      :ets.new(:template_fingerprint_cache, [
        :set,
        :private,
        {:read_concurrency, true}
      ])

    # Initialize empty embedding matrix
    initial_embeddings = Nx.broadcast(0.0, {0, @fingerprint_size})

    state = %{
      templates: %{},
      embeddings: initial_embeddings,
      template_ids: [],
      fingerprint_cache: cache,
      config: config,
      stats: %{
        total_pages_analyzed: 0,
        templates_created: 0,
        duplicates_detected: 0,
        avg_clustering_time_ms: 0.0,
        memory_usage_mb: 0.0
      }
    }

    Logger.info("TemplateClustering started with config: #{inspect(config)}")

    # Schedule periodic compaction
    schedule_compaction(config.update_interval)

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:analyze_page, feature_vector, url}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Generate fingerprint for the page
      fingerprint = generate_structure_fingerprint(feature_vector.features.dom_structural)

      # Find similar templates
      case find_similar_template(fingerprint, state) do
        {:found, template_id, similarity} ->
          # Update existing template
          updated_state =
            update_template_with_page(template_id, url, fingerprint, similarity, state)

          result = %{
            template_id: template_id,
            is_duplicate: similarity > state.config.similarity_threshold,
            similarity: similarity,
            cluster_size: get_template_size(template_id, updated_state),
            confidence:
              calculate_confidence(similarity, get_template_size(template_id, updated_state)),
            fingerprint: fingerprint
          }

          # Update stats
          end_time = System.monotonic_time(:millisecond)
          new_stats = update_stats_single(state.stats, end_time - start_time, result.is_duplicate)
          final_state = %{updated_state | stats: new_stats}

          {:reply, {:ok, result}, final_state}

        {:not_found} ->
          # Create new template
          template_id = generate_template_id()
          updated_state = create_new_template(template_id, url, fingerprint, state)

          result = %{
            template_id: template_id,
            is_duplicate: false,
            similarity: 1.0,
            cluster_size: 1,
            confidence: 1.0,
            fingerprint: fingerprint
          }

          # Update stats
          end_time = System.monotonic_time(:millisecond)

          new_stats =
            update_stats_single(state.stats, end_time - start_time, false)
            |> Map.update!(:templates_created, &(&1 + 1))

          final_state = %{updated_state | stats: new_stats}

          {:reply, {:ok, result}, final_state}
      end
    rescue
      e ->
        Logger.error("Page analysis failed: #{inspect(e)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:cluster_batch, page_data}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Generate fingerprints for all pages
      fingerprints =
        Enum.map(page_data, fn {feature_vector, _url} ->
          generate_structure_fingerprint(feature_vector.features.dom_structural)
        end)

      # Stack into batch tensor for EXLA processing
      batch_fingerprints = Nx.stack(fingerprints)

      # Perform batch similarity computation
      results =
        if map_size(state.templates) > 0 do
          batch_find_similar_templates(batch_fingerprints, state)
        else
          # No existing templates - all are new
          Enum.map(fingerprints, fn _ -> {:not_found} end)
        end

      # Process results and update state
      {final_results, updated_state} =
        Enum.zip([page_data, fingerprints, results])
        |> Enum.map_reduce(state, fn {{_feature_vector, url}, fingerprint, similarity_result},
                                     acc_state ->
          case similarity_result do
            {:found, template_id, similarity} ->
              new_state =
                update_template_with_page(template_id, url, fingerprint, similarity, acc_state)

              result = %{
                template_id: template_id,
                is_duplicate: similarity > acc_state.config.similarity_threshold,
                similarity: similarity,
                cluster_size: get_template_size(template_id, new_state),
                confidence:
                  calculate_confidence(similarity, get_template_size(template_id, new_state)),
                fingerprint: fingerprint
              }

              {result, new_state}

            {:not_found} ->
              template_id = generate_template_id()
              new_state = create_new_template(template_id, url, fingerprint, acc_state)

              result = %{
                template_id: template_id,
                is_duplicate: false,
                similarity: 1.0,
                cluster_size: 1,
                confidence: 1.0,
                fingerprint: fingerprint
              }

              {result, new_state}
          end
        end)

      # Update batch statistics
      end_time = System.monotonic_time(:millisecond)
      batch_time = end_time - start_time
      duplicates_count = Enum.count(final_results, & &1.is_duplicate)
      new_templates_count = Enum.count(final_results, &(&1.cluster_size == 1))

      updated_stats = %{
        updated_state.stats
        | total_pages_analyzed: updated_state.stats.total_pages_analyzed + Enum.count(page_data),
          templates_created: updated_state.stats.templates_created + new_templates_count,
          duplicates_detected: updated_state.stats.duplicates_detected + duplicates_count,
          avg_clustering_time_ms:
            update_avg_time(
              updated_state.stats.avg_clustering_time_ms,
              updated_state.stats.total_pages_analyzed,
              batch_time
            )
      }

      final_state = %{updated_state | stats: updated_stats}

      {:reply, {:ok, final_results}, final_state}
    rescue
      e ->
        Logger.error("Batch clustering failed: #{inspect(e)}")
        {:reply, {:error, :clustering_failed}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_template_stats, _from, state) do
    memory_usage = calculate_memory_usage(state)

    stats =
      Map.merge(state.stats, %{
        active_templates: map_size(state.templates),
        total_memory_usage_mb: memory_usage,
        embedding_matrix_size: Nx.shape(state.embeddings),
        cache_size: :ets.info(state.fingerprint_cache, :size),
        avg_cluster_size: calculate_avg_cluster_size(state.templates)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:get_template_info, template_id}, _from, state) do
    case Map.get(state.templates, template_id) do
      nil -> {:reply, {:error, :not_found}, state}
      template -> {:reply, {:ok, template}, state}
    end
  end

  @impl GenServer
  def handle_cast(:compact_templates, state) do
    Logger.info("Starting template compaction")
    compacted_state = compact_similar_templates(state)

    Logger.info(
      "Template compaction completed: #{map_size(state.templates)} -> #{map_size(compacted_state.templates)} templates"
    )

    {:noreply, compacted_state}
  end

  @impl GenServer
  def handle_cast(:reset_clustering, state) do
    Logger.warning("Resetting clustering state - all templates cleared")

    new_state = %{
      state
      | templates: %{},
        embeddings: Nx.broadcast(0.0, {0, @fingerprint_size}),
        template_ids: [],
        stats: %{
          total_pages_analyzed: 0,
          templates_created: 0,
          duplicates_detected: 0,
          avg_clustering_time_ms: 0.0,
          memory_usage_mb: 0.0
        }
    }

    :ets.delete_all_objects(state.fingerprint_cache)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:compact_templates, state) do
    GenServer.cast(self(), :compact_templates)
    schedule_compaction(state.config.update_interval)
    {:noreply, state}
  end

  ## Private Functions

  @spec generate_structure_fingerprint(map()) :: Nx.t()
  defp generate_structure_fingerprint(dom_features) do
    # Extract key structural features and normalize
    feature_values =
      @structure_features
      |> Enum.map(fn feature_key ->
        value = Map.get(dom_features, feature_key, 0)
        normalize_feature_value(feature_key, value)
      end)

    # Extend with derived features for better discrimination
    derived_features = [
      # Ratios and relationships
      safe_divide(dom_features.text_to_html_ratio, 1.0),
      safe_divide(dom_features.link_count, dom_features.element_count),
      safe_divide(dom_features.form_count, dom_features.element_count),
      safe_divide(dom_features.image_count, dom_features.element_count),
      safe_divide(dom_features.script_count, dom_features.element_count),

      # Complexity indicators
      dom_features.max_nesting_depth / 15.0,
      dom_features.attribute_diversity,
      min(1.0, dom_features.unique_tag_count / 30.0),

      # Structure patterns
      case dom_features.heading_count do
        0 -> 0.0
        1 -> 0.3
        2..3 -> 0.6
        4..6 -> 0.8
        _ -> 1.0
      end,
      case dom_features.list_count do
        0 -> 0.0
        1..2 -> 0.4
        3..5 -> 0.7
        _ -> 1.0
      end,
      case dom_features.table_count do
        0 -> 0.0
        1 -> 0.5
        _ -> 1.0
      end
    ]

    # Combine all features
    all_features = feature_values ++ derived_features

    # Pad or truncate to fingerprint size
    feature_count = Enum.count(all_features)

    final_features =
      cond do
        feature_count < @fingerprint_size ->
          all_features ++ List.duplicate(0.0, @fingerprint_size - feature_count)

        feature_count > @fingerprint_size ->
          Enum.take(all_features, @fingerprint_size)

        true ->
          all_features
      end

    # Convert to tensor and normalize
    fingerprint = Nx.tensor(final_features)
    norm = Nx.LinAlg.norm(fingerprint)

    case Nx.to_number(norm) do
      # Zero vector
      +0.0 -> fingerprint
      # L2 normalization
      _ -> Nx.divide(fingerprint, norm)
    end
  end

  @spec normalize_feature_value(atom(), number()) :: float()
  defp normalize_feature_value(feature_key, value) do
    # Normalize features to [0, 1] range based on typical values
    case feature_key do
      :element_count -> min(1.0, value / 500.0)
      :unique_tag_count -> min(1.0, value / 30.0)
      :max_nesting_depth -> min(1.0, value / 15.0)
      :avg_nesting_depth -> min(1.0, value / 10.0)
      :link_count -> min(1.0, value / 100.0)
      :form_count -> min(1.0, value / 10.0)
      :image_count -> min(1.0, value / 50.0)
      :table_count -> min(1.0, value / 5.0)
      :list_count -> min(1.0, value / 20.0)
      :heading_count -> min(1.0, value / 10.0)
      :script_count -> min(1.0, value / 20.0)
      :style_count -> min(1.0, value / 10.0)
      :meta_count -> min(1.0, value / 20.0)
      # Already 0-1
      :attribute_diversity -> value
      :id_attribute_count -> min(1.0, value / 100.0)
      :class_attribute_count -> min(1.0, value / 200.0)
      # Default normalization
      _ -> min(1.0, value / 100.0)
    end
  end

  @spec safe_divide(number(), number()) :: float()
  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator

  @spec find_similar_template(Nx.t(), state()) ::
          {:found, String.t(), float()} | {:not_found}
  defp find_similar_template(fingerprint, state) do
    if state.templates == %{} do
      {:not_found}
    else
      # Compute similarities using EXLA
      similarities = compute_cosine_similarities(fingerprint, state.embeddings)
      max_similarity = Nx.reduce_max(similarities) |> Nx.to_number()

      if max_similarity > state.config.similarity_threshold do
        # Find the index of maximum similarity
        max_index =
          similarities
          |> Nx.argmax()
          |> Nx.to_number()

        template_id = Enum.at(state.template_ids, max_index)
        {:found, template_id, max_similarity}
      else
        {:not_found}
      end
    end
  end

  @spec batch_find_similar_templates(Nx.t(), state()) :: [
          {:found, String.t(), float()} | {:not_found}
        ]
  defp batch_find_similar_templates(batch_fingerprints, state) do
    if state.templates == %{} do
      batch_size = Nx.shape(batch_fingerprints) |> elem(0)
      List.duplicate({:not_found}, batch_size)
    else
      # Batch cosine similarity computation
      similarity_matrix = compute_batch_cosine_similarities(batch_fingerprints, state.embeddings)

      # Find max similarities for each input
      max_similarities = Nx.reduce_max(similarity_matrix, axes: [1])
      max_indices = Nx.argmax(similarity_matrix, axis: 1)

      # Convert to results
      max_similarities
      |> Nx.to_flat_list()
      |> Enum.zip(Nx.to_flat_list(max_indices))
      |> Enum.map(fn {similarity, index} ->
        if similarity > state.config.similarity_threshold do
          template_id = Enum.at(state.template_ids, index)
          {:found, template_id, similarity}
        else
          {:not_found}
        end
      end)
    end
  end

  @spec compute_cosine_similarities(Nx.t(), Nx.t()) :: Nx.t()
  defp compute_cosine_similarities(fingerprint, embeddings) do
    # fingerprint: {fingerprint_size}
    # embeddings: {num_templates, fingerprint_size}

    if Nx.shape(embeddings) |> elem(0) == 0 do
      Nx.tensor([])
    else
      # Reshape fingerprint for broadcasting
      fingerprint_reshaped = Nx.reshape(fingerprint, {1, @fingerprint_size})

      # Compute dot products (cosine similarity for normalized vectors)
      Nx.dot(fingerprint_reshaped, [1], embeddings, [1])
      |> Nx.squeeze(axes: [0])
    end
  end

  @spec compute_batch_cosine_similarities(Nx.t(), Nx.t()) :: Nx.t()
  defp compute_batch_cosine_similarities(batch_fingerprints, embeddings) do
    # batch_fingerprints: {batch_size, fingerprint_size}
    # embeddings: {num_templates, fingerprint_size}

    if Nx.shape(embeddings) |> elem(0) == 0 do
      batch_size = Nx.shape(batch_fingerprints) |> elem(0)
      Nx.broadcast(0.0, {batch_size, 1})
    else
      # Matrix multiplication: batch_fingerprints @ embeddings^T
      Nx.dot(batch_fingerprints, [1], embeddings, [1])
    end
  end

  @spec update_template_with_page(String.t(), String.t(), Nx.t(), float(), state()) :: state()
  defp update_template_with_page(template_id, url, fingerprint, similarity, state) do
    template = Map.get(state.templates, template_id)

    # Update template with new page
    updated_template = %{
      template
      | pages: [url | template.pages],
        page_count: template.page_count + 1,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
        avg_similarity:
          (template.avg_similarity * (template.page_count - 1) + similarity) / template.page_count
    }

    # Update centroid (running average)
    # Learning rate
    alpha = 1.0 / template.page_count

    updated_centroid =
      Nx.add(
        Nx.multiply(template.centroid, 1.0 - alpha),
        Nx.multiply(fingerprint, alpha)
      )

    final_template = %{updated_template | centroid: updated_centroid}

    # Update template in state
    updated_templates = Map.put(state.templates, template_id, final_template)

    # Update embeddings matrix
    template_index = Enum.find_index(state.template_ids, &(&1 == template_id))

    updated_embeddings =
      case template_index do
        nil ->
          # Template not in embeddings yet (shouldn't happen)
          state.embeddings

        index ->
          # Update the centroid in embeddings matrix
          Nx.indexed_put(
            state.embeddings,
            Nx.tensor([[index]]),
            Nx.reshape(updated_centroid, {1, @fingerprint_size})
          )
      end

    %{
      state
      | templates: updated_templates,
        embeddings: updated_embeddings,
        stats: %{state.stats | total_pages_analyzed: state.stats.total_pages_analyzed + 1}
    }
  end

  @spec create_new_template(String.t(), String.t(), Nx.t(), state()) :: state()
  defp create_new_template(template_id, url, fingerprint, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Extract domain pattern
    domain_pattern = url |> URI.parse() |> Map.get(:host)

    new_template = %{
      template_id: template_id,
      centroid: fingerprint,
      pages: [url],
      page_count: 1,
      creation_time: now,
      last_updated: now,
      avg_similarity: 1.0,
      domain_pattern: domain_pattern
    }

    # Add to templates map
    updated_templates = Map.put(state.templates, template_id, new_template)

    # Add to embeddings matrix
    updated_embeddings =
      case Nx.shape(state.embeddings) |> elem(0) do
        0 ->
          # First template
          Nx.reshape(fingerprint, {1, @fingerprint_size})

        _ ->
          # Concatenate new template
          Nx.concatenate([state.embeddings, Nx.reshape(fingerprint, {1, @fingerprint_size})],
            axis: 0
          )
      end

    # Update template IDs list
    updated_template_ids = state.template_ids ++ [template_id]

    %{
      state
      | templates: updated_templates,
        embeddings: updated_embeddings,
        template_ids: updated_template_ids,
        stats: %{state.stats | total_pages_analyzed: state.stats.total_pages_analyzed + 1}
    }
  end

  @spec generate_template_id() :: String.t()
  defp generate_template_id do
    timestamp = System.system_time(:millisecond)
    random = :rand.uniform(999_999)
    "tpl_#{timestamp}_#{random}"
  end

  @spec get_template_size(String.t(), state()) :: non_neg_integer()
  defp get_template_size(template_id, state) do
    case Map.get(state.templates, template_id) do
      nil -> 0
      template -> template.page_count
    end
  end

  @spec calculate_confidence(float(), non_neg_integer()) :: float()
  defp calculate_confidence(similarity, cluster_size) do
    # Higher similarity and larger cluster = higher confidence
    similarity_confidence = similarity
    size_confidence = min(1.0, cluster_size / 10.0)

    similarity_confidence * 0.7 + size_confidence * 0.3
  end

  @spec compact_similar_templates(state()) :: state()
  defp compact_similar_templates(state) do
    # Find templates that should be merged
    templates_list = Map.values(state.templates)

    if Enum.count(templates_list) < 2 do
      state
    else
      # Compute pairwise similarities
      merge_candidates =
        find_merge_candidates(templates_list, state.config.similarity_threshold + 0.05)

      # Perform merges
      Enum.reduce(merge_candidates, state, fn {template1_id, template2_id}, acc_state ->
        merge_templates(template1_id, template2_id, acc_state)
      end)
    end
  end

  @spec find_merge_candidates([template_cluster()], float()) :: [{String.t(), String.t()}]
  defp find_merge_candidates(templates, threshold) do
    # Simple pairwise comparison for merging
    template_count = Enum.count(templates)

    for i <- 0..(template_count - 2),
        j <- (i + 1)..(template_count - 1) do
      template1 = Enum.at(templates, i)
      template2 = Enum.at(templates, j)

      similarity = Nx.dot(template1.centroid, template2.centroid) |> Nx.to_number()

      if similarity > threshold do
        {template1.template_id, template2.template_id}
      else
        nil
      end
    end
    |> Enum.filter(&(&1 != nil))
  end

  @spec merge_templates(String.t(), String.t(), state()) :: state()
  defp merge_templates(template1_id, template2_id, state) do
    template1 = Map.get(state.templates, template1_id)
    template2 = Map.get(state.templates, template2_id)

    if template1 && template2 do
      # Merge into template1, remove template2
      total_pages = template1.page_count + template2.page_count

      merged_template = %{
        template_id: template1_id,
        centroid:
          Nx.add(
            Nx.multiply(template1.centroid, template1.page_count / total_pages),
            Nx.multiply(template2.centroid, template2.page_count / total_pages)
          ),
        pages: template1.pages ++ template2.pages,
        page_count: total_pages,
        creation_time: min(template1.creation_time, template2.creation_time),
        last_updated: max(template1.last_updated, template2.last_updated),
        avg_similarity: (template1.avg_similarity + template2.avg_similarity) / 2.0,
        # Keep first domain pattern
        domain_pattern: template1.domain_pattern
      }

      # Update templates map
      updated_templates =
        state.templates
        |> Map.put(template1_id, merged_template)
        |> Map.delete(template2_id)

      # Update embeddings and template_ids
      template2_index = Enum.find_index(state.template_ids, &(&1 == template2_id))

      updated_embeddings =
        case template2_index do
          nil ->
            state.embeddings

          index ->
            # Remove the embedding at index
            embedding_size = state.embeddings |> Nx.shape() |> elem(0)

            {before_slice, after_slice} = {
              Nx.slice_along_axis(state.embeddings, 0, index, axis: 0),
              Nx.slice_along_axis(state.embeddings, index + 1, embedding_size - index - 1,
                axis: 0
              )
            }

            case {Nx.shape(before_slice) |> elem(0), Nx.shape(after_slice) |> elem(0)} do
              {0, 0} -> Nx.broadcast(0.0, {0, @fingerprint_size})
              {0, _} -> after_slice
              {_, 0} -> before_slice
              {_, _} -> Nx.concatenate([before_slice, after_slice], axis: 0)
            end
        end

      updated_template_ids = List.delete(state.template_ids, template2_id)

      %{
        state
        | templates: updated_templates,
          embeddings: updated_embeddings,
          template_ids: updated_template_ids
      }
    else
      state
    end
  end

  @spec calculate_memory_usage(state()) :: float()
  defp calculate_memory_usage(state) do
    # Estimate memory usage in MB
    # ~1KB per template
    templates_size = map_size(state.templates) * 1024

    embeddings_size =
      case Nx.shape(state.embeddings) do
        # 4 bytes per float32
        {rows, cols} -> rows * cols * 4
        _ -> 0
      end

    cache_size = :ets.info(state.fingerprint_cache, :memory) * :erlang.system_info(:wordsize)

    (templates_size + embeddings_size + cache_size) / (1024 * 1024)
  end

  @spec calculate_avg_cluster_size(map()) :: float()
  defp calculate_avg_cluster_size(templates) when templates == %{}, do: 0.0

  defp calculate_avg_cluster_size(templates) do
    total_pages = templates |> Map.values() |> Enum.map(& &1.page_count) |> Enum.sum()
    total_pages / Enum.count(templates)
  end

  @spec update_stats_single(map(), non_neg_integer(), boolean()) :: map()
  defp update_stats_single(stats, elapsed_time_ms, is_duplicate) do
    new_total = stats.total_pages_analyzed + 1

    new_avg_time =
      (stats.avg_clustering_time_ms * stats.total_pages_analyzed + elapsed_time_ms) / new_total

    updated_stats = %{
      stats
      | total_pages_analyzed: new_total,
        avg_clustering_time_ms: new_avg_time
    }

    if is_duplicate do
      %{updated_stats | duplicates_detected: stats.duplicates_detected + 1}
    else
      updated_stats
    end
  end

  @spec update_avg_time(float(), non_neg_integer(), non_neg_integer()) :: float()
  defp update_avg_time(current_avg, count, new_time) when count > 0 do
    (current_avg * count + new_time) / (count + 1)
  end

  defp update_avg_time(_current_avg, 0, new_time) do
    new_time * 1.0
  end

  @spec schedule_compaction(pos_integer()) :: reference()
  defp schedule_compaction(interval) do
    Process.send_after(self(), :compact_templates, interval)
  end
end
