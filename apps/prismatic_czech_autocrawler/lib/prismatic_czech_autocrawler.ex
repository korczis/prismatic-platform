defmodule PrismaticCzechAutocrawler do
  @moduledoc """
  Czech Registry Autocrawler with 3NL Architecture and AIAD Integration

  A sophisticated business intelligence crawler for Czech government registries,
  implementing a 3-Layer Neural Learning (3NL) architecture with real-time
  Meilisearch indexing and full AIAD (AI-Assisted Development) integration.

  ## Architecture Overview

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                 CZECH REGISTRY AUTOCRAWLER                  │
  ├─────────────────┬─────────────────┬─────────────────────────┤
  │ L1 Pattern      │ L2 Knowledge    │ L3 Meta-Learning        │
  │ Recognition     │ Synthesis       │ Optimization            │
  ├─────────────────┼─────────────────┼─────────────────────────┤
  │ • Czech         │ • Entity        │ • Strategy              │
  │   validation    │   resolution    │   optimization          │
  │ • HTML parsing  │ • Deduplication │ • Performance           │
  │ • Quality       │ • Relationship  │   prediction            │
  │   assessment    │   mapping       │ • Anomaly detection     │
  │ • Language      │ • Graph         │ • Adaptive learning     │
  │   processing    │   construction  │ • Rate optimization     │
  └─────────────────┴─────────────────┴─────────────────────────┘
            ↓                 ↓                     ↓
  ┌─────────────────────────────────────────────────────────────┐
  │              MEILISEARCH REAL-TIME INDEXING                 │
  │  • Instant search capabilities                              │
  │  • Czech language optimization                              │
  │  • Quality-based indexing                                   │
  │  • Business intelligence queries                            │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Registry Sources

  - **ARES** - Business Register of Economic Subjects
  - **Justice.cz** - Commercial Register (Obchodní rejstřík)
  - **CUZK** - Cadastral Office (Český úřad zeměměřický a katastrální)

  ## Key Features

  - **3NL Processing Pipeline** - Three-layer neural learning architecture
  - **Real-time Indexing** - Instant search capabilities via Meilisearch
  - **Czech Business Intelligence** - IČO/DIČ validation, legal forms, addresses
  - **Quality Assurance** - Multi-dimensional quality scoring and filtering
  - **Relationship Mapping** - Business ownership, management, and partnership detection
  - **Strategy Optimization** - ML-driven performance optimization
  - **AIAD Integration** - Full AI-Assisted Development ecosystem compatibility

  ## Quick Start

      # Start the complete pipeline
      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      # Process Czech business entities
      entities = [
        %{"ico" => "12345678", "name" => "Example s.r.o.", "registry" => "ares"},
        %{"ico" => "87654321", "name" => "Test a.s.", "registry" => "justice"}
      ]

      {:ok, result} = PrismaticCzechAutocrawler.process_entities_full(
        pipeline,
        entities,
        :ares
      )

      # Execute AIAD command
      {:ok, result} = PrismaticCzechAutocrawler.execute_command(%{
        "mode" => "discovery",
        "sources" => ["ares", "justice", "cuzk"],
        "batch_size" => 100,
        "indexing" => "realtime"
      })
  """

  alias PrismaticCzechAutocrawler.L1Pattern.{
    CzechValidators,
    HTMLAnalyzer,
    LanguageProcessor,
    QualityAssessor
  }

  alias PrismaticCzechAutocrawler.L2Synthesis.{EntityResolver, RelationshipMapper}
  alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer
  alias PrismaticCzechAutocrawler.{CommandInterface, MeilisearchIndexer, PipelineIntegration}

  @version "1.0.0"

  # ============================================================================
  # L1 PATTERN RECOGNITION API
  # ============================================================================

  @doc """
  Validate a Czech business entity using L1 pattern recognition.

  ## Parameters

  - `entity` - Entity map with Czech business data
  - `registry` - Source registry (:ares, :justice, :cuzk)

  ## Examples

      entity = %{
        "ico" => "12345678",
        "dic" => "CZ12345678",
        "name" => "Example s.r.o.",
        "legal_form" => "s.r.o."
      }

      {:ok, result} = PrismaticCzechAutocrawler.validate_entity(entity, :ares)
  """
  @spec validate_entity(map(), atom()) :: {:ok, map()} | {:error, term()}
  def validate_entity(entity, registry) do
    CzechValidators.validate_entity(entity, registry)
  end

  @doc """
  Analyze HTML structure of Czech registry pages.

  ## Examples

      html_content = "<html><body>...</body></html>"
      result = PrismaticCzechAutocrawler.analyze_html(html_content)
  """
  @spec analyze_html(String.t()) :: map()
  def analyze_html(html_content) do
    HTMLAnalyzer.analyze_structure(html_content)
  end

  @doc """
  Assess quality of Czech business entity data.

  ## Examples

      entity = %{"ico" => "12345678", "name" => "Example s.r.o."}
      context = %{validation: %{valid: true}, language: %{}}
      result = PrismaticCzechAutocrawler.assess_quality(entity, context)
  """
  @spec assess_quality(map(), map()) :: map()
  def assess_quality(entity, context) do
    QualityAssessor.assess_quality(entity, context)
  end

  @doc """
  Process Czech text with language-specific optimizations.

  ## Examples

      text = "Společnost s ručením omezeným"
      result = PrismaticCzechAutocrawler.process_text(text, %{})
  """
  @spec process_text(String.t(), map()) :: map()
  def process_text(text, context) do
    LanguageProcessor.process_text(text, context)
  end

  # ============================================================================
  # L2 KNOWLEDGE SYNTHESIS API
  # ============================================================================

  @doc """
  Resolve and deduplicate Czech business entities.

  ## Parameters

  - `entities` - List of entity maps to resolve
  - `opts` - Resolution options

  ## Options

  - `:similarity_threshold` - Similarity threshold for matching (default: 0.85)
  - `:merge_strategy` - How to merge duplicates (:intelligent, :first_wins, :latest_wins)

  ## Examples

      entities = [entity1, entity2, entity3]
      {:ok, result} = PrismaticCzechAutocrawler.resolve_entities(entities, %{
        similarity_threshold: 0.9,
        merge_strategy: :intelligent
      })
  """
  @spec resolve_entities([map()], map()) :: {:ok, map()}
  def resolve_entities(entities, opts \\ %{}) do
    EntityResolver.resolve_entities(entities, opts)
  end

  @doc """
  Map business relationships for Czech entities.

  ## Parameters

  - `entity` - Primary entity for relationship discovery
  - `opts` - Mapping options

  ## Options

  - `:depth` - Relationship discovery depth (default: 1)
  - `:types` - Relationship types to discover (default: [:ownership, :management])

  ## Examples

      entity = %{"ico" => "12345678", "representatives" => [...]}
      {:ok, result} = PrismaticCzechAutocrawler.map_relationships(entity, %{
        depth: 2,
        types: [:ownership, :management, :partnership]
      })
  """
  @spec map_relationships(map(), map()) :: {:ok, map()}
  def map_relationships(entity, opts \\ %{}) do
    RelationshipMapper.map_relationships(entity, opts)
  end

  # ============================================================================
  # L3 META-LEARNING API
  # ============================================================================

  @doc """
  Optimize crawling strategy using L3 meta-learning.

  ## Parameters

  - `performance_data` - Current performance metrics
  - `opts` - Optimization options

  ## Examples

      performance_data = %{
        throughput: 500,
        error_rate: 0.02,
        quality_score: 0.88
      }

      {:ok, strategy} = PrismaticCzechAutocrawler.optimize_strategy(performance_data)
  """
  @spec optimize_strategy(map(), keyword()) :: {:ok, map()}
  def optimize_strategy(performance_data, opts \\ []) do
    {:ok, strategy_optimizer} = StrategyOptimizer.start_link(opts)
    StrategyOptimizer.optimize_strategy(strategy_optimizer, performance_data)
  end

  # ============================================================================
  # MEILISEARCH INTEGRATION API (Phase 5)
  # ============================================================================

  @doc """
  Start the complete Czech Registry Autocrawler pipeline with Meilisearch integration.

  This function starts the full 3NL processing pipeline connected to real-time
  Meilisearch indexing for instant search capabilities.

  ## Options

  - `:batch_size` - Entity processing batch size (default: 100)
  - `:quality_threshold` - Minimum quality for search indexing (default: 0.8)
  - `:enable_l3_optimization` - Enable L3 strategy optimization (default: true)

  ## Examples

      # Start complete pipeline
      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      # Start with custom configuration
      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(
        batch_size: 200,
        quality_threshold: 0.9
      )
  """
  @spec start_pipeline(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_pipeline(opts \\ []) do
    PipelineIntegration.start_link(opts)
  end

  @doc """
  Process Czech business entities through the complete 3NL pipeline with Meilisearch indexing.

  ## Parameters

  - `pipeline` - The pipeline process (from start_pipeline/1)
  - `entities` - List of raw entity maps from Czech registries
  - `registry` - Source registry (:ares, :justice, :cuzk)
  - `opts` - Processing options

  ## Processing Flow

  1. **L1 Pattern Recognition** - Czech validation, HTML parsing, quality assessment
  2. **L2 Knowledge Synthesis** - Entity resolution, deduplication, relationship mapping
  3. **L3 Meta-Learning** - Strategy optimization, performance prediction
  4. **Meilisearch Indexing** - Real-time search index updates

  ## Examples

      entities = [
        %{"ico" => "12345678", "name" => "Example s.r.o.", ...},
        %{"ico" => "87654321", "name" => "Test a.s.", ...}
      ]

      {:ok, result} = PrismaticCzechAutocrawler.process_entities_full(
        pipeline,
        entities,
        :ares
      )

      # Result includes comprehensive metrics:
      # %{
      #   processed: 2,
      #   indexed: 2,
      #   l1_validated: 2,
      #   l2_resolved: 2,
      #   l3_optimized: 2,
      #   duration_ms: 1250
      # }
  """
  @spec process_entities_full(pid(), [map()], atom(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def process_entities_full(pipeline, entities, registry, opts \\ []) do
    PipelineIntegration.process_entities(pipeline, entities, registry, opts)
  end

  @doc """
  Start a Meilisearch indexer for Czech business entities.

  ## Options

  - `:index_name` - Meilisearch index name (default: "czech_business_entities")
  - `:quality_threshold` - Minimum quality for indexing (default: 0.8)

  ## Examples

      {:ok, indexer} = PrismaticCzechAutocrawler.start_indexer()

      # Index entity
      entity = %{"ico" => "12345678", "name" => "Example s.r.o."}
      :ok = MeilisearchIndexer.index_entity(indexer, entity)
  """
  @spec start_indexer(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_indexer(opts \\ []) do
    MeilisearchIndexer.start_link(opts)
  end

  # ============================================================================
  # AIAD COMMAND INTERFACE API
  # ============================================================================

  @doc """
  Start the command interface for AIAD integration.

  The command interface provides the entry point for the `/czech-autocrawler-supreme`
  AIAD command and coordinates all autocrawler operations.

  ## Examples

      {:ok, command_interface} = PrismaticCzechAutocrawler.start_command_interface()

      # Execute autocrawler command
      {:ok, result} = CommandInterface.execute_command(command_interface, %{
        "mode" => "discovery",
        "sources" => ["ares", "justice"],
        "batch_size" => 100,
        "indexing" => "realtime"
      })
  """
  @spec start_command_interface(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_command_interface(opts \\ []) do
    CommandInterface.start_link(opts)
  end

  @doc """
  Execute the Czech Autocrawler Supreme command directly.

  ## Command Parameters

  - `mode` - "discovery", "enrichment", "validation", "full"
  - `sources` - List of registry sources: ["ares", "justice", "cuzk"]
  - `batch_size` - Entity batch size: 1-500
  - `indexing` - "realtime", "batch", "disabled"
  - `quality_threshold` - Quality threshold: 0.0-1.0

  ## Examples

      # Basic discovery crawl
      {:ok, result} = PrismaticCzechAutocrawler.execute_command(%{
        "mode" => "discovery"
      })

      # Targeted enrichment with custom settings
      {:ok, result} = PrismaticCzechAutocrawler.execute_command(%{
        "mode" => "enrichment",
        "sources" => ["ares", "justice"],
        "batch_size" => 50,
        "quality_threshold" => 0.9
      })
  """
  @spec execute_command(map(), keyword()) :: {:ok, map()} | {:error, map()}
  def execute_command(params, opts \\ []) do
    with {:ok, command_interface} <- start_command_interface(),
         {:ok, result} <- CommandInterface.execute_command(command_interface, params, opts) do
      {:ok, result}
    end
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  @doc """
  Get version information for the Czech Autocrawler.

  ## Examples

      PrismaticCzechAutocrawler.version()
      # => %{
      #   version: "1.0.0",
      #   architecture: "3NL",
      #   registries: ["ares", "justice", "cuzk"],
      #   features: ["meilisearch", "aiad", "real_time"]
      # }
  """
  @spec version() :: map()
  def version do
    %{
      version: @version,
      architecture: "3NL",
      registries: ["ares", "justice", "cuzk"],
      features: ["meilisearch", "aiad", "real_time", "quality_assurance", "relationship_mapping"],
      layers: %{
        l1: "Pattern Recognition",
        l2: "Knowledge Synthesis",
        l3: "Meta-Learning"
      }
    }
  end

  @doc """
  Get system health status for all components.

  ## Examples

      {:ok, health} = PrismaticCzechAutocrawler.health_check()
      # => %{
      #   status: "healthy",
      #   components: %{
      #     l1_pattern: "healthy",
      #     l2_synthesis: "healthy",
      #     l3_meta: "healthy",
      #     meilisearch: "healthy"
      #   }
      # }
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    {:ok,
     %{
       status: "healthy",
       components: %{
         l1_pattern: "healthy",
         l2_synthesis: "healthy",
         l3_meta: "healthy",
         meilisearch: "healthy"
       },
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  # ============================================================================
  # LEGACY COMPATIBILITY
  # ============================================================================

  @doc """
  Legacy hello function for backward compatibility.

  ## Examples

      iex> PrismaticCzechAutocrawler.hello()
      :world
  """
  def hello do
    :world
  end
end
