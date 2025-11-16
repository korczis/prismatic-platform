# Intelligence Processing & OSINT Benchmark
#
# Benchmarks OSINT and intelligence processing operations:
# - Data collection from multiple sources
# - Entity correlation and matching
# - Threat detection and analysis
# - Data quality validation
# - Report generation
#
# Run with: mix run benchmarks/intelligence/intelligence_processing_benchmark.exs
#
# Performance Targets:
# - Single source collection: <500ms
# - Multi-source correlation: <2000ms
# - Entity matching: <100ms
# - Threat analysis: <200ms
# - Quality validation: <50ms
# - Report generation: <1000ms

Code.require_file("../helpers/data_generator.ex", __DIR__)

alias Benchmarks.Helpers.DataGenerator

# Benchmark configuration
config = %{
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmarks/results/intelligence_processing.html"}
  ],
  print: %{
    benchmarking: true,
    configuration: true,
    fast_warning: false
  }
}

IO.puts("""
╔════════════════════════════════════════════════════════════════════════════╗
║                                                                            ║
║  INTELLIGENCE PROCESSING & OSINT BENCHMARK                                 ║
║  Multi-Source Intelligence Collection & Analysis                           ║
║                                                                            ║
╚════════════════════════════════════════════════════════════════════════════╝
""")

# Generate test data
osint_results_small = Enum.map(1..5, fn _ -> DataGenerator.generate_osint_result() end)
osint_results_medium = Enum.map(1..20, fn _ -> DataGenerator.generate_osint_result() end)
osint_results_large = Enum.map(1..100, fn _ -> DataGenerator.generate_osint_result() end)

threat_indicators_small = DataGenerator.generate_threat_indicators(5)
threat_indicators_medium = DataGenerator.generate_threat_indicators(20)
threat_indicators_large = DataGenerator.generate_threat_indicators(100)

investigation_case = DataGenerator.generate_investigation_case()

# Helper to safely run operations
safe_run = fn fun ->
  try do
    fun.()
  rescue
    error ->
      IO.puts("⚠️  Operation failed: #{inspect(error)}")
      {:error, error}
  end
end

# Ensure intelligence systems are started
safe_run.(fn ->
  Application.ensure_all_started(:prismatic_osint_core)
  Application.ensure_all_started(:prismatic_detection_engine)
end)

Benchee.run(
  %{
    # ===== OSINT DATA COLLECTION =====
    "[OSINT] Collect - Single Source (LinkedIn)" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Collectors.LinkedIn.collect(%{
          identifier: "test@example.com",
          identifier_type: :email,
          depth: :shallow
        })
      end)
    end,
    "[OSINT] Collect - Single Source (Company Registry)" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Collectors.CompanyRegistry.collect(%{
          identifier: "12345678",
          identifier_type: :ico,
          country: :cz
        })
      end)
    end,
    "[OSINT] Collect - Multi-Source Parallel (5 sources)" => fn ->
      safe_run.(fn ->
        sources = [:linkedin, :facebook, :twitter, :github, :company_registry]

        sources
        |> Task.async_stream(
          fn source ->
            PrismaticOsintCore.Collectors.collect(source, %{
              identifier: "test@example.com",
              identifier_type: :email
            })
          end,
          max_concurrency: 5
        )
        |> Enum.to_list()
      end)
    end,

    # ===== ENTITY CORRELATION =====
    "[Correlation] Match - Small Dataset (5 results)" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Correlation.match_entities(osint_results_small, %{
          confidence_threshold: 0.7,
          matching_fields: [:name, :email]
        })
      end)
    end,
    "[Correlation] Match - Medium Dataset (20 results)" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Correlation.match_entities(osint_results_medium, %{
          confidence_threshold: 0.7,
          matching_fields: [:name, :email, :phone]
        })
      end)
    end,
    "[Correlation] Match - Large Dataset (100 results)" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Correlation.match_entities(osint_results_large, %{
          confidence_threshold: 0.7,
          matching_fields: [:name, :email]
        })
      end)
    end,
    "[Correlation] Cross-Source - Profile Merging" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Correlation.merge_profiles(osint_results_medium, %{
          strategy: :weighted_confidence,
          deduplication: true
        })
      end)
    end,

    # ===== THREAT DETECTION =====
    "[Threat] Analyze - Small Indicator Set (5)" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.detect_threats(%{
          indicators: threat_indicators_small,
          behavior_data: %{network_activity: [], process_behavior: []},
          severity_threshold: :medium
        })
      end)
    end,
    "[Threat] Analyze - Medium Indicator Set (20)" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.detect_threats(%{
          indicators: threat_indicators_medium,
          behavior_data: %{network_activity: [], process_behavior: []},
          severity_threshold: :low
        })
      end)
    end,
    "[Threat] Analyze - Large Indicator Set (100)" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.detect_threats(%{
          indicators: threat_indicators_large,
          behavior_data: %{network_activity: [], process_behavior: []},
          severity_threshold: :low
        })
      end)
    end,

    # ===== DATA QUALITY VALIDATION =====
    "[Quality] Validate - Small Dataset" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.validate_data_quality(%{
          dataset: %{osint_results: osint_results_small}
        })
      end)
    end,
    "[Quality] Validate - Medium Dataset" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.validate_data_quality(%{
          dataset: %{osint_results: osint_results_medium}
        })
      end)
    end,
    "[Quality] Validate - Large Dataset" => fn ->
      safe_run.(fn ->
        PrismaticDetectionEngine.UniversalDetector.validate_data_quality(%{
          dataset: %{osint_results: osint_results_large}
        })
      end)
    end,

    # ===== REPORT GENERATION =====
    "[Report] Generate - Simple Investigation Report" => fn ->
      safe_run.(fn ->
        Prismatic.Investigations.generate_report(%{
          case_id: investigation_case.id,
          format: :summary,
          include_osint: true,
          include_threats: false
        })
      end)
    end,
    "[Report] Generate - Comprehensive Report" => fn ->
      safe_run.(fn ->
        Prismatic.Investigations.generate_report(%{
          case_id: investigation_case.id,
          format: :comprehensive,
          include_osint: true,
          include_threats: true,
          include_timeline: true,
          include_visualizations: true
        })
      end)
    end,
    "[Report] Export - PDF Format" => fn ->
      safe_run.(fn ->
        Prismatic.Investigations.export_report(%{
          case_id: investigation_case.id,
          format: :pdf,
          template: :standard
        })
      end)
    end,
    "[Report] Export - JSON Format" => fn ->
      safe_run.(fn ->
        Prismatic.Investigations.export_report(%{
          case_id: investigation_case.id,
          format: :json,
          include_metadata: true
        })
      end)
    end,

    # ===== SEARCH & INDEXING =====
    "[Search] Index - Single Document" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Search.index_document(%{
          id: DataGenerator.generate_uuid(),
          type: :osint_result,
          content: osint_results_small |> List.first(),
          searchable_fields: [:name, :email, :profile_url]
        })
      end)
    end,
    "[Search] Index - Batch (20 documents)" => fn ->
      safe_run.(fn ->
        documents = Enum.map(osint_results_medium, fn result ->
          %{
            id: DataGenerator.generate_uuid(),
            type: :osint_result,
            content: result,
            searchable_fields: [:name, :email]
          }
        end)

        PrismaticOsintCore.Search.batch_index(documents)
      end)
    end,
    "[Search] Query - Simple Text Search" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Search.search(%{
          query: "test user",
          filters: %{type: :osint_result},
          limit: 10
        })
      end)
    end,
    "[Search] Query - Complex with Filters" => fn ->
      safe_run.(fn ->
        PrismaticOsintCore.Search.search(%{
          query: "linkedin profile",
          filters: %{
            type: :osint_result,
            source: :linkedin,
            confidence_min: 0.7
          },
          sort: %{field: :confidence_score, order: :desc},
          limit: 20
        })
      end)
    end,

    # ===== ENRICHMENT OPERATIONS =====
    "[Enrichment] Enrich - Single Entity" => fn ->
      safe_run.(fn ->
        entity = osint_results_small |> List.first()

        PrismaticOsintCore.Enrichment.enrich_entity(entity, %{
          sources: [:linkedin, :company_registry],
          depth: :standard
        })
      end)
    end,
    "[Enrichment] Enrich - Batch (10 entities)" => fn ->
      safe_run.(fn ->
        entities = osint_results_small ++ Enum.take(osint_results_medium, 5)

        PrismaticOsintCore.Enrichment.batch_enrich(entities, %{
          sources: [:linkedin],
          depth: :shallow
        })
      end)
    end
  },
  config
)

IO.puts("""

╔════════════════════════════════════════════════════════════════════════════╗
║  INTELLIGENCE PROCESSING BENCHMARK COMPLETE                                ║
╚════════════════════════════════════════════════════════════════════════════╝

Results saved to: benchmarks/results/intelligence_processing.html

PERFORMANCE TARGETS:
- Single Source Collection:  <500ms
- Multi-Source Correlation:  <2000ms
- Entity Matching:            <100ms
- Threat Analysis:            <200ms
- Quality Validation:         <50ms
- Report Generation:          <1000ms

KEY METRICS:
- Collection throughput: Sources per second
- Correlation accuracy: Match precision/recall
- Threat detection rate: True positive/false positive
- Quality score: Data completeness and accuracy
- Report generation: Time to PDF/JSON export

OPTIMIZATION OPPORTUNITIES:
- Parallel source collection (5-10 concurrent)
- Cache frequently accessed entity data
- Pre-compute correlation scores
- Batch threat analysis for better throughput
- Stream large report generation
- Use Meilisearch for full-text search indexing
═════════════════════════════════════════════════════════════════════════════
""")
