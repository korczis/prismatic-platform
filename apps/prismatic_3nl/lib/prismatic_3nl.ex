defmodule Prismatic3NL do
  @moduledoc """
  Prismatic 3NL - Three Neural Logic Levels Integration Layer

  This module provides a unified interface for coordinating three levels
  of neural-symbolic reasoning:

  ## Architecture

  ### L1: Logical Layer
  - Propositional and predicate logic
  - Rule-based inference engines
  - Knowledge base management
  - Constraint satisfaction

  ### L2: Neural Layer
  - Pattern recognition and classification
  - Feature extraction and embedding
  - Similarity matching
  - Anomaly detection

  ### L3: Linguistic Layer
  - Natural language understanding
  - Semantic parsing and analysis
  - Context management
  - Language generation

  ## Pipeline Flow

  ```
  Input --> L1 (Logic) --> L2 (Neural) --> L3 (Linguistic) --> Output
              |              |               |
              +<-- Feedback --+-- Feedback ---+
  ```

  ## Usage

      # Process a query through all three levels
      {:ok, result} = Prismatic3NL.process_query("What are the risks?", context)

      # Get multi-layer explanation
      {:ok, explanation} = Prismatic3NL.explain_reasoning(result, :detailed)

      # Route adaptively based on query complexity
      {:ok, result} = Prismatic3NL.adaptive_route(query, options)

  ## Integration Points

  - **ARCHER SUPREME**: Full integration with command infrastructure
  - **MEGA-EVOLVE**: Compatible with evolution pipelines
  - **MCP**: Model Context Protocol support for external tools
  - **Prismatic Agents**: Agent-based task delegation

  ## Performance Monitoring

  The system provides comprehensive telemetry:
  - Per-layer latency tracking
  - Cross-layer communication metrics
  - Fusion quality scores
  - Real-time performance dashboards

  ## Multi-Language Support

  Supported languages:
  - English (EN) - Primary
  - Czech (CS) - Full support
  - German (DE) - Full support
  - French (FR) - Full support
  """

  alias Prismatic3NL.Layers.{L1Logic, L2Neural, L3Linguistic}
  alias Prismatic3NL.{Coordinator, FusionEngine, PerformanceMonitor, Pipeline}

  @type query :: String.t() | map()
  @type context :: map()
  @type layer :: :l1 | :l2 | :l3
  @type language :: :en | :cs | :de | :fr
  @type result :: %{
          query: query(),
          layers: %{l1: map(), l2: map(), l3: map()},
          fused: map(),
          metadata: map()
        }
  @type explanation_level :: :brief | :standard | :detailed | :debug
  @type options :: keyword()

  # ============================================================================
  # Main 3NL Pipeline API
  # ============================================================================

  @doc """
  Process a query through the full 3NL pipeline.

  This is the primary entry point for 3NL processing. The query flows through
  all three layers with bidirectional feedback loops.

  ## Parameters

  - `query` - The input query (string or structured map)
  - `context` - Processing context with optional parameters

  ## Options (via context)

  - `:timeout` - Maximum processing time (default: 30_000ms)
  - `:parallel` - Enable parallel layer processing (default: true)
  - `:feedback` - Enable feedback loops (default: true)
  - `:layers` - Specific layers to use (default: [:l1, :l2, :l3])

  ## Examples

      iex> Prismatic3NL.process_query("What are the security risks?", %{domain: "cybersecurity"})
      {:ok, %{
        query: "What are the security risks?",
        layers: %{l1: %{...}, l2: %{...}, l3: %{...}},
        fused: %{answer: "...", confidence: 0.92, sources: [...]},
        metadata: %{duration_ms: 145, layers_used: [:l1, :l2, :l3]}
      }}
  """
  @spec process_query(query(), context()) :: {:ok, result()} | {:error, term()}
  def process_query(query, context \\ %{}) do
    Coordinator.process(query, context)
  end

  @doc """
  Process a query asynchronously, returning a task reference.

  ## Examples

      task = Prismatic3NL.process_query_async("Complex query", context)
      # Do other work...
      {:ok, result} = Task.await(task, 60_000)
  """
  @spec process_query_async(query(), context()) :: Task.t()
  def process_query_async(query, context \\ %{}) do
    Task.async(fn -> process_query(query, context) end)
  end

  @doc """
  Generate a multi-layer explanation of the reasoning process.

  ## Explanation Levels

  - `:brief` - One-line summary
  - `:standard` - Key reasoning steps
  - `:detailed` - Full trace with intermediate results
  - `:debug` - Complete internal state dump

  ## Examples

      {:ok, explanation} = Prismatic3NL.explain_reasoning(result, :detailed)
      IO.puts(explanation.narrative)
  """
  @spec explain_reasoning(result(), explanation_level()) :: {:ok, map()} | {:error, term()}
  def explain_reasoning(result, level \\ :standard) do
    FusionEngine.generate_explanation(result, level)
  end

  @doc """
  Route a query adaptively based on complexity and context.

  The system analyzes the query to determine the optimal processing strategy:
  - Simple factual queries may only need L1
  - Pattern-based queries may prioritize L2
  - Complex linguistic queries may emphasize L3
  - Hybrid queries use full pipeline with weighted fusion

  ## Examples

      {:ok, result} = Prismatic3NL.adaptive_route(query, %{
        complexity_threshold: 0.7,
        prefer_speed: true
      })
  """
  @spec adaptive_route(query(), map()) :: {:ok, result()} | {:error, term()}
  def adaptive_route(query, options \\ %{}) do
    Pipeline.adaptive_route(query, options)
  end

  @doc """
  Process multiple queries in batch with optimized resource usage.

  ## Options

  - `:concurrency` - Maximum concurrent queries (default: System.schedulers_online())
  - `:ordered` - Maintain input order in results (default: true)
  - `:timeout` - Per-query timeout (default: 30_000ms)

  ## Examples

      queries = ["Query 1", "Query 2", "Query 3"]
      {:ok, results} = Prismatic3NL.batch_process(queries, context, concurrency: 4)
  """
  @spec batch_process([query()], context(), keyword()) :: {:ok, [result()]} | {:error, term()}
  def batch_process(queries, context \\ %{}, opts \\ []) do
    Pipeline.batch_process(queries, context, opts)
  end

  # ============================================================================
  # Layer-Specific Operations
  # ============================================================================

  @doc """
  Process through a specific layer only.

  Useful for testing, debugging, or when only partial processing is needed.

  ## Examples

      {:ok, l1_result} = Prismatic3NL.process_layer(:l1, query, context)
  """
  @spec process_layer(layer(), query(), context()) :: {:ok, map()} | {:error, term()}
  def process_layer(:l1, query, context), do: L1Logic.process(query, context)
  def process_layer(:l2, query, context), do: L2Neural.process(query, context)
  def process_layer(:l3, query, context), do: L3Linguistic.process(query, context)

  @doc """
  Get the current status of all layers.

  ## Examples

      {:ok, status} = Prismatic3NL.layer_status()
  """
  @spec layer_status :: {:ok, map()} | {:error, term()}
  def layer_status do
    Coordinator.get_layer_status()
  end

  # ============================================================================
  # Cross-Layer Communication
  # ============================================================================

  @doc """
  Send data from one layer to another with optional transformation.

  ## Examples

      {:ok, transformed} = Prismatic3NL.cross_layer_transfer(:l1, :l2, l1_facts)
  """
  @spec cross_layer_transfer(layer(), layer(), map()) :: {:ok, map()} | {:error, term()}
  def cross_layer_transfer(from_layer, to_layer, data) do
    FusionEngine.transfer(from_layer, to_layer, data)
  end

  @doc """
  Fuse results from multiple layers into a coherent output.

  ## Fusion Strategies

  - `:weighted` - Weight by confidence scores
  - `:consensus` - Require agreement across layers
  - `:cascade` - Sequential refinement
  - `:ensemble` - Voting-based combination

  ## Examples

      {:ok, fused} = Prismatic3NL.fuse_results(layer_results, strategy: :weighted)
  """
  @spec fuse_results(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def fuse_results(layer_results, opts \\ []) do
    FusionEngine.fuse(layer_results, opts)
  end

  # ============================================================================
  # Performance and Monitoring
  # ============================================================================

  @doc """
  Get real-time performance metrics.

  ## Examples

      {:ok, metrics} = Prismatic3NL.get_metrics()
  """
  @spec get_metrics :: {:ok, map()} | {:error, term()}
  def get_metrics do
    PerformanceMonitor.get_metrics()
  end

  @doc """
  Get performance metrics for a specific layer.
  """
  @spec get_layer_metrics(layer()) :: {:ok, map()} | {:error, term()}
  def get_layer_metrics(layer) do
    PerformanceMonitor.get_layer_metrics(layer)
  end

  @doc """
  Run a performance benchmark across all layers.

  ## Examples

      {:ok, benchmark} = Prismatic3NL.benchmark()
  """
  @spec benchmark(keyword()) :: {:ok, map()} | {:error, term()}
  def benchmark(opts \\ []) do
    PerformanceMonitor.run_benchmark(opts)
  end

  @doc """
  Health check for the entire 3NL system.

  ## Examples

      {:ok, health} = Prismatic3NL.health_check()
  """
  @spec health_check :: {:ok, map()} | {:error, term()}
  def health_check do
    Coordinator.health_check()
  end

  # ============================================================================
  # Configuration and Management
  # ============================================================================

  @doc """
  Update runtime configuration for a layer.

  Changes take effect immediately without restart.

  ## Examples

      :ok = Prismatic3NL.configure_layer(:l2, %{batch_size: 32, model: "enhanced"})
  """
  @spec configure_layer(layer(), map()) :: :ok | {:error, term()}
  def configure_layer(layer, config) do
    Coordinator.configure_layer(layer, config)
  end

  @doc """
  Get current configuration for all layers.
  """
  @spec get_configuration :: {:ok, map()} | {:error, term()}
  def get_configuration do
    Coordinator.get_configuration()
  end

  @doc """
  Trigger hot-code reload for a specific layer.

  ## Examples

      :ok = Prismatic3NL.hot_reload(:l2)
  """
  @spec hot_reload(layer()) :: :ok | {:error, term()}
  def hot_reload(layer) do
    Coordinator.hot_reload(layer)
  end

  # ============================================================================
  # L3 Linguistic Layer Direct Access
  # ============================================================================

  @doc """
  Extract entities from the given input (L3 layer shortcut).

  ## Examples

      iex> Prismatic3NL.extract_entities("John Smith lives in Prague")
      {:ok, [
        %{type: :person, value: "John Smith", start: 0, stop: 10},
        %{type: :location, value: "Prague", start: 20, stop: 26}
      ]}
  """
  @spec extract_entities(String.t(), options()) :: {:ok, list(map())} | {:error, term()}
  def extract_entities(input, opts \\ []) do
    language = Keyword.get(opts, :language, :en)
    L3Linguistic.extract_entities(input, language)
  end

  @doc """
  Analyze sentiment of the given input (L3 layer shortcut).

  ## Examples

      iex> Prismatic3NL.analyze_sentiment("I love this product!")
      {:ok, %{sentiment: :positive, score: 0.92, ...}}
  """
  @spec analyze_sentiment(String.t(), options()) :: {:ok, map()} | {:error, term()}
  def analyze_sentiment(input, opts \\ []) do
    language = Keyword.get(opts, :language, :en)
    L3Linguistic.analyze_sentiment(input, language)
  end

  @doc """
  Detect the language of the given text.

  ## Examples

      iex> Prismatic3NL.detect_language("Dobry den, jak se mate?")
      {:ok, :cs}
  """
  @spec detect_language(String.t()) :: {:ok, language()} | {:error, term()}
  def detect_language(text) do
    L3Linguistic.detect_language(text)
  end

  # ============================================================================
  # Integration Points
  # ============================================================================

  @doc """
  Process a query with ARCHER SUPREME integration.

  Delegates to ARCHER SUPREME for mission-critical processing with
  full observability and fault tolerance.
  """
  @spec archer_supreme_process(query(), context()) :: {:ok, result()} | {:error, term()}
  def archer_supreme_process(query, context) do
    context_with_archer = Map.put(context, :archer_supreme, true)
    Coordinator.process(query, context_with_archer)
  end

  @doc """
  Process with MCP (Model Context Protocol) tool integration.

  Enables external tool access during processing.
  """
  @spec mcp_process(query(), context()) :: {:ok, result()} | {:error, term()}
  def mcp_process(query, context) do
    context_with_mcp = Map.put(context, :mcp_enabled, true)
    Coordinator.process(query, context_with_mcp)
  end

  # ============================================================================
  # System Information
  # ============================================================================

  @doc """
  Get system information and version.
  """
  @spec info :: map()
  def info do
    %{
      name: "Prismatic 3NL",
      version: Application.spec(:prismatic_3nl, :vsn) |> to_string(),
      description: "Three Neural Logic Levels Integration Layer",
      layers: [:l1_logic, :l2_neural, :l3_linguistic],
      supported_languages: [:en, :cs, :de, :fr],
      features: [
        :full_pipeline_processing,
        :adaptive_routing,
        :cross_layer_fusion,
        :bidirectional_feedback,
        :hot_code_reload,
        :circuit_breakers,
        :telemetry_integration,
        :archer_supreme_integration,
        :mcp_support,
        :batch_processing
      ],
      status: :operational
    }
  end
end
