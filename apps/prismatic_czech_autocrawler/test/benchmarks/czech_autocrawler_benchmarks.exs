defmodule PrismaticCzechAutocrawler.Benchmarks do
  @moduledoc """
  Comprehensive Benchee benchmark suite for Czech Registry Autocrawler.

  Benchmarks all layers (L1, L2, L3) and integration scenarios to measure
  performance characteristics and identify optimization opportunities.

  Run with: mix run test/benchmarks/czech_autocrawler_benchmarks.exs
  """

  alias PrismaticCzechAutocrawler.L1Pattern.{
    CzechValidators,
    HTMLAnalyzer,
    LanguageProcessor,
    QualityAssessor
  }

  alias PrismaticCzechAutocrawler.L2Synthesis.{EntityResolver, RelationshipMapper}
  alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer
  alias PrismaticCzechAutocrawler.{MeilisearchIndexer, PipelineIntegration}
  alias PrismaticCzechAutocrawler

  # Sample data for benchmarking
  @sample_entity %{
    "ico" => "25596641",
    "name" => "Google Czech Republic s.r.o.",
    "dic" => "CZ25596641",
    "legal_form" => "s.r.o.",
    "address" => "Václavské náměstí 1552/12, Nové Město, 110 00 Praha 1"
  }

  @sample_html """
  <html>
    <head><title>ARES - Administrativní registr ekonomických subjektů</title></head>
    <body>
      <div class="company-detail">
        <h2>Základní údaje subjektu</h2>
        <table class="table-basic">
          <tr><td class="label">Obchodní firma:</td><td class="value">Google Czech Republic s.r.o.</td></tr>
          <tr><td class="label">IČO:</td><td class="value">25596641</td></tr>
          <tr><td class="label">DIČ:</td><td class="value">CZ25596641</td></tr>
          <tr><td class="label">Právní forma:</td><td class="value">Společnost s ručením omezeným</td></tr>
        </table>
      </div>
    </body>
  </html>
  """

  @czech_text "České dráhy, a.s. je největší česká společnost v oblasti železniční dopravy a poskytuje komplexní služby v oblasti osobní i nákladní dopravy."

  # Generate test datasets of various sizes
  def generate_entities(count) do
    for i <- 1..count do
      %{
        "ico" => "#{i}" |> String.pad_leading(8, "0"),
        "name" => "Test Company #{i} s.r.o.",
        "dic" => "CZ#{i}" |> String.pad_leading(10, "0"),
        "legal_form" => Enum.random(["s.r.o.", "a.s.", "k.s.", "v.o.s."]),
        "address" =>
          "Test Address #{i}, #{Enum.random(["Praha", "Brno", "Ostrava"])} #{Enum.random(1..10)}",
        "registry" => Enum.random(["ares", "justice", "cuzk"])
      }
    end
  end

  def generate_entities_with_relationships(count) do
    entities = generate_entities(count)

    Enum.map(entities, fn entity ->
      if rem(String.to_integer(entity["ico"]), 10) < 3 do
        # 30% of entities have relationships
        Map.merge(entity, %{
          "shareholders" => [
            %{"name" => "Shareholder #{entity["ico"]}", "share_percentage" => 60.0},
            %{"name" => "Minority Holder #{entity["ico"]}", "share_percentage" => 40.0}
          ],
          "management" => [
            %{"name" => "CEO #{entity["ico"]}", "position" => "Chief Executive Officer"},
            %{"name" => "CFO #{entity["ico"]}", "position" => "Chief Financial Officer"}
          ]
        })
      else
        entity
      end
    end)
  end

  def run_benchmarks do
    IO.puts("\n🚀 Starting Czech Registry Autocrawler Performance Benchmarks")
    IO.puts("=" |> String.duplicate(80))

    run_l1_benchmarks()
    run_l2_benchmarks()
    run_l3_benchmarks()
    run_integration_benchmarks()
    run_meilisearch_benchmarks()
    run_scalability_benchmarks()

    IO.puts("\n✅ All benchmarks completed!")
  end

  defp run_l1_benchmarks do
    IO.puts("\n📊 L1 Pattern Recognition Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    Benchee.run(
      %{
        "IČO validation" => fn ->
          CzechValidators.validate_ico("25596641")
        end,
        "DIČ validation" => fn ->
          CzechValidators.validate_dic("CZ25596641")
        end,
        "Entity validation (basic)" => fn ->
          CzechValidators.validate_entity(@sample_entity, :ares)
        end,
        "Entity validation (complete)" => fn ->
          complete_entity =
            Map.merge(@sample_entity, %{
              "phone" => "+420123456789",
              "email" => "test@example.cz",
              "website" => "https://example.cz"
            })

          CzechValidators.validate_entity(complete_entity, :ares)
        end
      },
      time: 5,
      memory_time: 2,
      title: "L1 Czech Validators Performance",
      print: [fast_warning: false]
    )

    Benchee.run(
      %{
        "HTML analysis (small)" => fn ->
          HTMLAnalyzer.analyze_structure(@sample_html)
        end,
        "HTML analysis (large)" => fn ->
          large_html = String.duplicate(@sample_html, 10)
          HTMLAnalyzer.analyze_structure(large_html)
        end,
        "Entity data extraction" => fn ->
          HTMLAnalyzer.extract_entity_data(@sample_html)
        end,
        "Page type detection" => fn ->
          HTMLAnalyzer.detect_page_type(@sample_html)
        end
      },
      time: 5,
      memory_time: 2,
      title: "L1 HTML Analyzer Performance"
    )

    Benchee.run(
      %{
        "Quality assessment (basic)" => fn ->
          QualityAssessor.assess_quality(@sample_entity, %{})
        end,
        "Quality assessment (with context)" => fn ->
          context = %{
            validation: %{ico: %{valid: true, score: 1.0}, name: %{valid: true, score: 0.9}},
            language: %{czech_score: 0.85}
          }

          QualityAssessor.assess_quality(@sample_entity, context)
        end,
        "Completeness calculation" => fn ->
          QualityAssessor.calculate_completeness_score(@sample_entity)
        end,
        "Consistency calculation" => fn ->
          QualityAssessor.calculate_consistency_score(@sample_entity)
        end
      },
      time: 5,
      memory_time: 2,
      title: "L1 Quality Assessor Performance"
    )

    Benchee.run(
      %{
        "Text processing (short)" => fn ->
          LanguageProcessor.process_text("Test s.r.o.", %{})
        end,
        "Text processing (long)" => fn ->
          LanguageProcessor.process_text(@czech_text, %{})
        end,
        "Language detection" => fn ->
          LanguageProcessor.detect_language(@czech_text)
        end,
        "Diacritic analysis" => fn ->
          LanguageProcessor.analyze_diacritics(@czech_text)
        end,
        "Text normalization" => fn ->
          LanguageProcessor.normalize_text(@czech_text, %{lowercase: true, trim: true})
        end
      },
      time: 5,
      memory_time: 2,
      title: "L1 Language Processor Performance"
    )
  end

  defp run_l2_benchmarks do
    IO.puts("\n📊 L2 Knowledge Synthesis Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    # Prepare datasets
    small_entities = generate_entities(10)
    medium_entities = generate_entities(50)
    large_entities = generate_entities(200)

    # Add some duplicates
    duplicated_entities = medium_entities ++ Enum.take(medium_entities, 10)

    entity_with_relationships = %{
      "ico" => "12345678",
      "name" => "Test Company",
      "shareholders" => [
        %{"name" => "Major Shareholder", "share_percentage" => 60.0},
        %{"name" => "Minor Shareholder", "share_percentage" => 40.0}
      ],
      "subsidiaries" => [
        %{"name" => "Subsidiary 1", "ownership_percentage" => 100.0},
        %{"name" => "Subsidiary 2", "ownership_percentage" => 75.0}
      ]
    }

    Benchee.run(
      %{
        "Entity resolution (10 entities)" => fn ->
          EntityResolver.resolve_entities(small_entities, %{similarity_threshold: 0.8})
        end,
        "Entity resolution (50 entities)" => fn ->
          EntityResolver.resolve_entities(medium_entities, %{similarity_threshold: 0.8})
        end,
        "Entity resolution (200 entities)" => fn ->
          EntityResolver.resolve_entities(large_entities, %{similarity_threshold: 0.8})
        end,
        "Duplicate detection (60 entities, 20% duplicates)" => fn ->
          EntityResolver.resolve_entities(duplicated_entities, %{similarity_threshold: 0.85})
        end,
        "Similarity calculation" => fn ->
          EntityResolver.calculate_similarity(
            Enum.at(small_entities, 0),
            Enum.at(small_entities, 1)
          )
        end
      },
      time: 10,
      memory_time: 3,
      title: "L2 Entity Resolver Performance"
    )

    Benchee.run(
      %{
        "Relationship mapping (simple)" => fn ->
          RelationshipMapper.map_relationships(entity_with_relationships, %{depth: 1})
        end,
        "Relationship mapping (deep)" => fn ->
          RelationshipMapper.map_relationships(entity_with_relationships, %{depth: 3})
        end,
        "Network analysis" => fn ->
          relationships = [
            %{source_entity: %{"ico" => "A"}, target_entity: %{"ico" => "B"}, strength: 0.8},
            %{source_entity: %{"ico" => "B"}, target_entity: %{"ico" => "C"}, strength: 0.6},
            %{source_entity: %{"ico" => "A"}, target_entity: %{"ico" => "C"}, strength: 0.4}
          ]

          RelationshipMapper.analyze_network_structure(relationships)
        end,
        "Pattern extraction" => fn ->
          relationships =
            for i <- 1..20 do
              %{
                type: Enum.random([:ownership, :management, :partnership]),
                strength: :rand.uniform(),
                target_entity: %{"name" => "Entity #{i}"}
              }
            end

          RelationshipMapper.extract_relationship_patterns(relationships)
        end
      },
      time: 8,
      memory_time: 3,
      title: "L2 Relationship Mapper Performance"
    )
  end

  defp run_l3_benchmarks do
    IO.puts("\n📊 L3 Meta-Learning Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    performance_data = %{
      throughput: 450,
      error_rate: 0.05,
      quality_score: 0.82,
      response_time: 2500,
      registry_distribution: %{ares: 0.6, justice: 0.3, cuzk: 0.1}
    }

    time_patterns = %{
      hourly_success_rates:
        Enum.into(8..17, %{}, fn hour ->
          {hour, 0.7 + :rand.uniform() * 0.3}
        end)
    }

    Benchee.run(
      %{
        "Strategy optimization (basic)" => fn ->
          {:ok, pid} = StrategyOptimizer.start_link([])
          result = StrategyOptimizer.optimize_strategy(pid, performance_data)
          GenServer.stop(pid)
          result
        end,
        "Strategy optimization (with history)" => fn ->
          {:ok, pid} = StrategyOptimizer.start_link([])

          # Add historical data
          for i <- 1..20 do
            historical =
              Map.put(
                performance_data,
                :timestamp,
                ~N[2024-01-01 10:00:00] |> NaiveDateTime.add(i * 3600)
              )

            StrategyOptimizer.record_performance(pid, historical)
          end

          result = StrategyOptimizer.optimize_strategy(pid, performance_data)
          GenServer.stop(pid)
          result
        end,
        "Performance recording" => fn ->
          {:ok, pid} = StrategyOptimizer.start_link([])
          result = StrategyOptimizer.record_performance(pid, performance_data)
          GenServer.stop(pid)
          result
        end,
        "Pattern adaptation" => fn ->
          {:ok, pid} = StrategyOptimizer.start_link([])
          result = StrategyOptimizer.adapt_to_patterns(pid, time_patterns, %{current_hour: 12})
          GenServer.stop(pid)
          result
        end
      },
      time: 8,
      memory_time: 3,
      title: "L3 Strategy Optimizer Performance"
    )
  end

  defp run_integration_benchmarks do
    IO.puts("\n📊 Integration Pipeline Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    small_dataset = generate_entities(5)
    medium_dataset = generate_entities(25)
    large_dataset = generate_entities(100)

    Benchee.run(
      %{
        "Full pipeline (5 entities)" => fn ->
          {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 5)
          result = PrismaticCzechAutocrawler.process_entities_full(pipeline, small_dataset, :ares)
          GenServer.stop(pipeline)
          result
        end,
        "Full pipeline (25 entities)" => fn ->
          {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 10)

          result =
            PrismaticCzechAutocrawler.process_entities_full(pipeline, medium_dataset, :ares)

          GenServer.stop(pipeline)
          result
        end,
        "Full pipeline (100 entities)" => fn ->
          {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 20)
          result = PrismaticCzechAutocrawler.process_entities_full(pipeline, large_dataset, :ares)
          GenServer.stop(pipeline)
          result
        end,
        "Pipeline with L3 optimization" => fn ->
          {:ok, pipeline} =
            PrismaticCzechAutocrawler.start_pipeline(
              batch_size: 10,
              enable_l3_optimization: true
            )

          result =
            PrismaticCzechAutocrawler.process_entities_full(pipeline, medium_dataset, :ares)

          GenServer.stop(pipeline)
          result
        end
      },
      time: 15,
      memory_time: 5,
      title: "Integration Pipeline Performance",
      print: [fast_warning: false]
    )

    # Command interface benchmarks
    Benchee.run(
      %{
        "Command execution (discovery)" => fn ->
          PrismaticCzechAutocrawler.execute_command(%{
            "mode" => "discovery",
            "sources" => ["ares"],
            "batch_size" => 5,
            "test_data" => small_dataset
          })
        end,
        "Command execution (validation)" => fn ->
          PrismaticCzechAutocrawler.execute_command(%{
            "mode" => "validation",
            "entities" => small_dataset,
            "quality_threshold" => 0.8
          })
        end,
        "Command execution (enrichment)" => fn ->
          PrismaticCzechAutocrawler.execute_command(%{
            "mode" => "enrichment",
            "target_entities" => ["25596641"],
            "enrichment_sources" => ["all"]
          })
        end
      },
      time: 10,
      memory_time: 3,
      title: "Command Interface Performance"
    )
  end

  defp run_meilisearch_benchmarks do
    IO.puts("\n📊 Meilisearch Integration Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    small_entities = generate_entities(10)
    medium_entities = generate_entities(50)
    large_entities = generate_entities(200)

    Benchee.run(
      %{
        "Single entity indexing" => fn ->
          {:ok, indexer} =
            MeilisearchIndexer.start_link(index_name: "bench_single_#{System.unique_integer()}")

          result = MeilisearchIndexer.index_entity(indexer, @sample_entity, %{})
          GenServer.stop(indexer)
          result
        end,
        "Batch indexing (10 entities)" => fn ->
          {:ok, indexer} =
            MeilisearchIndexer.start_link(index_name: "bench_small_#{System.unique_integer()}")

          result = MeilisearchIndexer.index_entities_batch(indexer, small_entities, %{})
          GenServer.stop(indexer)
          result
        end,
        "Batch indexing (50 entities)" => fn ->
          {:ok, indexer} =
            MeilisearchIndexer.start_link(index_name: "bench_medium_#{System.unique_integer()}")

          result = MeilisearchIndexer.index_entities_batch(indexer, medium_entities, %{})
          GenServer.stop(indexer)
          result
        end,
        "Batch indexing (200 entities)" => fn ->
          {:ok, indexer} =
            MeilisearchIndexer.start_link(index_name: "bench_large_#{System.unique_integer()}")

          result = MeilisearchIndexer.index_entities_batch(indexer, large_entities, %{})
          GenServer.stop(indexer)
          result
        end
      },
      time: 12,
      memory_time: 4,
      title: "Meilisearch Indexing Performance",
      print: [fast_warning: false]
    )

    # Search performance (requires pre-indexed data)
    {:ok, search_indexer} =
      MeilisearchIndexer.start_link(index_name: "bench_search_#{System.unique_integer()}")

    MeilisearchIndexer.index_entities_batch(search_indexer, medium_entities, %{})

    Benchee.run(
      %{
        "Basic search" => fn ->
          MeilisearchIndexer.search(search_indexer, "Test Company", %{})
        end,
        "Filtered search" => fn ->
          MeilisearchIndexer.search(search_indexer, "", %{
            filter: ["legal_form = s.r.o."]
          })
        end,
        "Faceted search" => fn ->
          MeilisearchIndexer.search(search_indexer, "", %{
            facets: ["legal_form", "address"]
          })
        end,
        "Complex search query" => fn ->
          MeilisearchIndexer.search(search_indexer, "Test Company Praha", %{
            filter: ["legal_form = s.r.o."],
            facets: ["legal_form"],
            limit: 10
          })
        end
      },
      time: 8,
      memory_time: 3,
      title: "Meilisearch Search Performance"
    )

    GenServer.stop(search_indexer)
  end

  defp run_scalability_benchmarks do
    IO.puts("\n📊 Scalability and Memory Benchmarks")
    IO.puts("-" |> String.duplicate(50))

    # Memory usage benchmarks
    Benchee.run(
      %{
        "Memory: 100 entities" => fn ->
          entities = generate_entities(100)
          {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 25)
          result = PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)
          GenServer.stop(pipeline)
          result
        end,
        "Memory: 500 entities" => fn ->
          entities = generate_entities(500)
          {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 50)
          result = PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)
          GenServer.stop(pipeline)
          result
        end,
        "Memory: 1000 entities with relationships" => fn ->
          entities = generate_entities_with_relationships(1000)

          {:ok, pipeline} =
            PrismaticCzechAutocrawler.start_pipeline(
              batch_size: 100,
              enable_l3_optimization: true
            )

          result = PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)
          GenServer.stop(pipeline)
          result
        end
      },
      time: 20,
      memory_time: 8,
      title: "Scalability and Memory Performance",
      print: [fast_warning: false]
    )

    # Concurrent processing benchmarks
    Benchee.run(
      %{
        "Concurrent: 4 pipelines (25 entities each)" => fn ->
          tasks =
            for i <- 1..4 do
              Task.async(fn ->
                entities = generate_entities(25)
                {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 10)

                result =
                  PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)

                GenServer.stop(pipeline)
                result
              end)
            end

          Task.await_many(tasks, 30_000)
        end,
        "Concurrent: 8 pipelines (10 entities each)" => fn ->
          tasks =
            for i <- 1..8 do
              Task.async(fn ->
                entities = generate_entities(10)
                {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 5)

                result =
                  PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)

                GenServer.stop(pipeline)
                result
              end)
            end

          Task.await_many(tasks, 20_000)
        end
      },
      time: 15,
      memory_time: 5,
      title: "Concurrent Processing Performance",
      print: [fast_warning: false]
    )

    # Throughput benchmarks
    entity_sizes = [10, 50, 100, 200, 500]

    throughput_results =
      for size <- entity_sizes do
        entities = generate_entities(size)

        start_time = System.monotonic_time()

        {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: min(size, 50))
        {:ok, result} = PrismaticCzechAutocrawler.process_entities_full(pipeline, entities, :ares)
        GenServer.stop(pipeline)

        end_time = System.monotonic_time()
        duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)
        throughput = size / (duration_ms / 1000.0)

        {size, throughput, duration_ms}
      end

    IO.puts("\n📈 Throughput Analysis:")
    IO.puts("Entities | Throughput (entities/sec) | Duration (ms)")
    IO.puts("-" |> String.duplicate(55))

    for {size, throughput, duration} <- throughput_results do
      IO.puts(
        "#{String.pad_leading(to_string(size), 8)} | #{String.pad_leading("#{Float.round(throughput, 2)}", 24)} | #{duration}"
      )
    end
  end

  def generate_performance_report do
    IO.puts("\n📊 Generating Performance Report...")

    report = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      elixir_version: System.version(),
      otp_version: System.otp_release(),
      system_info: %{
        schedulers: System.schedulers(),
        memory: :erlang.memory(),
        system_architecture: :erlang.system_info(:system_architecture)
      },
      benchmark_results: "See individual benchmark outputs above"
    }

    report_json = Jason.encode!(report, pretty: true)

    File.write!(
      "performance_report_#{DateTime.utc_now() |> DateTime.to_date()}.json",
      report_json
    )

    IO.puts(
      "✅ Performance report saved to performance_report_#{DateTime.utc_now() |> DateTime.to_date()}.json"
    )
  end
end

# Run all benchmarks
PrismaticCzechAutocrawler.Benchmarks.run_benchmarks()
PrismaticCzechAutocrawler.Benchmarks.generate_performance_report()
