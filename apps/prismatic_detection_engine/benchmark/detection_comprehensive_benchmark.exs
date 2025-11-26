# Comprehensive Performance Benchmark for Universal Detection Engine
# BRAVO Squad Mission - Performance Revolution
#
# This benchmark suite measures performance across all 5 detection vectors
# and provides detailed metrics for optimization opportunities.
#
# Run with: mix run benchmark/detection_comprehensive_benchmark.exs
#

alias PrismaticDetectionEngine.UniversalDetector

# Benchmark configuration
Benchee.run(
  %{
    # ===== VECTOR A: Entity Detection & Correlation =====
    "Entity Detection (Small)" => fn ->
      UniversalDetector.detect_entities(%{
        entity_name: "Test Company",
        identifiers: %{ico: "12345678"},
        domains: [:czech_legal]
      })
    end,
    "Entity Detection (Medium)" => fn ->
      UniversalDetector.detect_entities(%{
        entity_name: "Test Company",
        identifiers: %{ico: "12345678", lei: "ABC123"},
        domains: [:czech_legal, :eu_institutions]
      })
    end,
    "Entity Detection (Large)" => fn ->
      UniversalDetector.detect_entities(%{
        entity_name: "Test Company",
        identifiers: %{ico: "12345678", lei: "ABC123", vat: "CZ12345678"},
        domains: [:czech_legal, :eu_institutions, :business_financial, :social_media]
      })
    end,

    # ===== VECTOR B: Threat Detection & Analysis =====
    "Threat Detection (5 indicators)" => fn ->
      UniversalDetector.detect_threats(%{
        indicators: ["192.168.1.1", "malicious.com", "bad-site.com", "evil.exe", "threat@example.com"],
        behavior_data: %{
          network_activity: [],
          process_behavior: []
        },
        severity_threshold: :medium
      })
    end,
    "Threat Detection (20 indicators)" => fn ->
      indicators = for i <- 1..20, do: "192.168.1.#{i}"

      UniversalDetector.detect_threats(%{
        indicators: indicators,
        behavior_data: %{
          network_activity: [],
          process_behavior: []
        },
        severity_threshold: :low
      })
    end,
    "Threat Detection (50 indicators)" => fn ->
      indicators = for i <- 1..50, do: "192.168.1.#{rem(i, 255)}"

      UniversalDetector.detect_threats(%{
        indicators: indicators,
        behavior_data: %{
          network_activity: [],
          process_behavior: []
        },
        severity_threshold: :low
      })
    end,

    # ===== VECTOR C: Data Quality Validation =====
    "Quality Validation (Small dataset)" => fn ->
      UniversalDetector.validate_data_quality(%{
        dataset: %{
          source_a: [
            %{
              name: "Test",
              email: "test@example.com",
              age: 30,
              timestamp: DateTime.truncate(DateTime.utc_now(), :second)
            }
          ]
        }
      })
    end,
    "Quality Validation (Medium dataset)" => fn ->
      records = for i <- 1..100 do
        %{
          name: "Test #{i}",
          email: "test#{i}@example.com",
          age: 20 + rem(i, 50),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      end

      UniversalDetector.validate_data_quality(%{
        dataset: %{
          source_a: records
        }
      })
    end,
    "Quality Validation (Large dataset)" => fn ->
      records = for i <- 1..500 do
        %{
          name: "Test #{i}",
          email: "test#{i}@example.com",
          age: 20 + rem(i, 50),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      end

      UniversalDetector.validate_data_quality(%{
        dataset: %{
          source_a: records
        }
      })
    end,

    # ===== VECTOR D: Pattern & Anomaly Detection =====
    "Pattern Detection (Small data)" => fn ->
      UniversalDetector.detect_anomalies(%{
        data: Enum.to_list(1..100),
        anomaly_threshold: 0.8,
        algorithms: [:statistical]
      })
    end,
    "Pattern Detection (Medium data)" => fn ->
      data = Enum.map(1..500, fn i -> if rem(i, 50) == 0, do: i * 10, else: i end)

      UniversalDetector.detect_anomalies(%{
        data: data,
        anomaly_threshold: 0.8,
        algorithms: [:statistical, :clustering]
      })
    end,
    "Pattern Detection (Large data)" => fn ->
      data = Enum.map(1..2000, fn i -> if rem(i, 100) == 0, do: i * 10, else: i end)

      UniversalDetector.detect_anomalies(%{
        data: data,
        anomaly_threshold: 0.8,
        algorithms: [:statistical, :isolation_forest, :clustering]
      })
    end,

    # ===== VECTOR E: Competitive Intelligence =====
    "Competitive Analysis (Basic)" => fn ->
      UniversalDetector.analyze_competitive_landscape(%{
        focus_company: "Test Corp",
        market_context: %{
          industry: "technology",
          geographic_scope: :global
        }
      })
    end,
    "Competitive Analysis (Standard)" => fn ->
      UniversalDetector.analyze_competitive_landscape(%{
        focus_company: "Test Corp",
        market_context: %{
          industry: "technology",
          geographic_scope: :global,
          time_horizon: :strategic
        },
        analysis_types: [:market_landscape, :innovation_tracking]
      })
    end,
    "Competitive Analysis (Comprehensive)" => fn ->
      UniversalDetector.analyze_competitive_landscape(%{
        focus_company: "Test Corp",
        market_context: %{
          industry: "technology",
          geographic_scope: :global,
          time_horizon: :strategic
        },
        analysis_types: [:market_landscape, :innovation_tracking, :strategic_analysis],
        competitors: [
          %{name: "Competitor 1", market_share: 20.0},
          %{name: "Competitor 2", market_share: 15.0},
          %{name: "Competitor 3", market_share: 10.0}
        ]
      })
    end,

    # ===== UNIFIED DETECTION (ALL VECTORS) =====
    "Unified Detection (Entity only)" => fn ->
      UniversalDetector.detect_all(
        %{
          entity_name: "Test Company",
          identifiers: %{ico: "12345678"},
          domains: [:czech_legal]
        },
        vectors: [:entity]
      )
    end,
    "Unified Detection (2 vectors)" => fn ->
      UniversalDetector.detect_all(
        %{
          entity_name: "Test Company",
          identifiers: %{ico: "12345678"},
          domains: [:czech_legal],
          dataset: %{
            source_a: [%{name: "Test", value: 0.9}]
          }
        },
        vectors: [:entity, :quality]
      )
    end,
    "Unified Detection (All 5 vectors)" => fn ->
      UniversalDetector.detect_all(
        %{
          entity_name: "Test Company",
          identifiers: %{ico: "12345678"},
          domains: [:czech_legal],
          indicators: ["192.168.1.1"],
          behavior_data: %{network_activity: [], process_behavior: []},
          dataset: %{source_a: [%{name: "Test", value: 0.9}]},
          data: Enum.to_list(1..100),
          focus_company: "Test Company",
          market_context: %{industry: "technology", geographic_scope: :global}
        },
        vectors: [:entity, :threat, :quality, :pattern, :competitive]
      )
    end
  },
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmark/results/detection_comprehensive.html"}
  ],
  print: %{
    benchmarking: true,
    configuration: true,
    fast_warning: false
  }
)

IO.puts("\n")
IO.puts("============================================================")
IO.puts("BRAVO SQUAD - COMPREHENSIVE DETECTION BENCHMARK COMPLETE")
IO.puts("============================================================")
IO.puts("")
IO.puts("Results saved to: benchmark/results/detection_comprehensive.html")
IO.puts("")
IO.puts("KEY METRICS:")
IO.puts("- Vector A (Entity): Entity correlation across OSINT sources")
IO.puts("- Vector B (Threat): Security threat detection and analysis")
IO.puts("- Vector C (Quality): Data quality validation (4 dimensions)")
IO.puts("- Vector D (Pattern): ML-powered anomaly detection")
IO.puts("- Vector E (Competitive): Market intelligence analysis")
IO.puts("- Unified Detection: All 5 vectors simultaneously")
IO.puts("")
IO.puts("OPTIMIZATION TARGETS:")
IO.puts("- Entity Detection: <50ms (current baseline TBD)")
IO.puts("- Threat Analysis: <100ms (current baseline TBD)")
IO.puts("- Quality Validation: <20ms (current baseline TBD)")
IO.puts("- Pattern Detection: <200ms (current baseline TBD)")
IO.puts("- Competitive Analysis: <500ms (current baseline TBD)")
IO.puts("- Unified (all vectors): <1000ms (current baseline TBD)")
IO.puts("============================================================")
