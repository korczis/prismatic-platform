defmodule PrismaticCzechAutocrawler.Integration.FullPipelineIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for the complete 3NL pipeline.

  Tests end-to-end processing from raw Czech registry data through
  L1→L2→L3→Meilisearch pipeline with real data scenarios.
  """

  use ExUnit.Case, async: false
  alias PrismaticCzechAutocrawler.{PipelineIntegration, MeilisearchIndexer, CommandInterface}
  alias PrismaticCzechAutocrawler

  # Real Czech company data for testing (publicly available)
  @real_company_data [
    %{
      "ico" => "25596641",
      "name" => "Google Czech Republic s.r.o.",
      "dic" => "CZ25596641",
      "legal_form" => "s.r.o.",
      "address" => "Václavské náměstí 1552/12, Nové Město, 110 00 Praha 1",
      "registry" => "ares",
      "founded" => "2006",
      "activity" => "Činnosti v oblasti informačních technologií"
    },
    %{
      "ico" => "27082440",
      "name" => "Microsoft s.r.o.",
      "dic" => "CZ27082440",
      "legal_form" => "s.r.o.",
      "address" => "Vyskočilova 1561/4a, Michle, 140 00 Praha 4",
      "registry" => "ares",
      "founded" => "2000",
      "activity" => "Výroba, obchod a služby neuvedené v přílohách 1 až 3 živnostenského zákona"
    },
    %{
      "ico" => "45274649",
      "name" => "Bohemia Interactive a.s.",
      "dic" => "CZ45274649",
      "legal_form" => "a.s.",
      "address" => "Jungmannova 934/35, Nové Město, 110 00 Praha 1",
      "registry" => "justice",
      "founded" => "1999",
      "activity" => "Výroba počítačových her"
    }
  ]

  @simulated_ares_html """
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
          <tr><td class="label">Sídlo:</td><td class="value">Václavské náměstí 1552/12, Nové Město, 110 00 Praha 1</td></tr>
        </table>
      </div>
    </body>
  </html>
  """

  describe "full 3NL pipeline integration" do
    test "processes real company data through complete pipeline" do
      # Start the complete pipeline
      assert {:ok, pipeline} =
               PrismaticCzechAutocrawler.start_pipeline(
                 batch_size: 10,
                 quality_threshold: 0.7,
                 enable_l3_optimization: true
               )

      # Process real company data through pipeline
      assert {:ok, result} =
               PrismaticCzechAutocrawler.process_entities_full(
                 pipeline,
                 @real_company_data,
                 :ares,
                 timeout: 30_000
               )

      # Validate overall processing results
      assert result.processed == 3
      # At least 2 should meet quality threshold
      assert result.indexed >= 2
      assert result.l1_validated == 3
      # Should detect some relationships
      assert result.l2_resolved >= 1
      # Should generate optimization insights
      assert result.l3_optimized == 1
      assert result.duration_ms < 30_000

      # Validate detailed results structure
      assert Map.has_key?(result, :entities)
      assert Map.has_key?(result, :quality_distribution)
      assert Map.has_key?(result, :processing_stages)

      # Check that entities went through all stages
      for entity <- result.entities do
        assert Map.has_key?(entity, :l1_results)
        assert Map.has_key?(entity, :l2_results)
        assert Map.has_key?(entity, :quality_assessment)

        # L1 validation results
        assert entity.l1_results.validation_passed == true
        assert entity.l1_results.overall_score >= 0.6

        # L2 resolution results
        assert is_map(entity.l2_results)
        assert Map.has_key?(entity.l2_results, :entity_resolution)

        # Quality assessment
        assert entity.quality_assessment.overall_score >= 0.0
        assert entity.quality_assessment.overall_score <= 1.0
      end

      # Clean up
      GenServer.stop(pipeline)
    end

    test "handles mixed quality data appropriately" do
      mixed_quality_data =
        @real_company_data ++
          [
            # Poor quality entity
            %{
              "ico" => "invalid",
              "name" => "Bad Company",
              "registry" => "unknown"
            },
            # Incomplete entity
            %{
              "ico" => "12345678",
              "name" => "Incomplete Ltd"
              # Missing required fields
            },
            # High quality entity
            %{
              "ico" => "00551023",
              "name" => "JetBrains s.r.o.",
              "dic" => "CZ00551023",
              "legal_form" => "s.r.o.",
              "address" => "Na hřebenech II 1718/10, Nusle, 140 00 Praha 4",
              "registry" => "ares",
              "founded" => "2000"
            }
          ]

      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(quality_threshold: 0.8)

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          mixed_quality_data,
          :mixed
        )

      # Should process all but index only high quality
      assert result.processed == 6
      # Quality filtering should occur
      assert result.indexed < result.processed
      assert result.quality_distribution.poor >= 1
      assert result.quality_distribution.excellent >= 1

      # Should have detailed error reporting
      assert Map.has_key?(result, :validation_errors)
      assert Map.has_key?(result, :quality_warnings)
      assert length(result.validation_errors) >= 1

      GenServer.stop(pipeline)
    end

    test "demonstrates learning and adaptation capabilities" do
      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(enable_l3_optimization: true)

      # Process initial batch
      initial_performance = %{
        throughput: 200,
        error_rate: 0.15,
        quality_score: 0.70
      }

      # Simulate processing with initial performance
      {:ok, strategy1} =
        PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer.optimize_strategy(
          Process.whereis(:"strategy_optimizer_#{:erlang.phash2(pipeline)}"),
          initial_performance
        )

      # Apply optimizations and process improved batch
      improved_data =
        Enum.map(@real_company_data, fn entity ->
          Map.put(entity, "processing_strategy", "optimized")
        end)

      {:ok, result2} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          improved_data,
          :ares
        )

      # Should show learning and adaptation
      assert result2.l3_optimized >= 1
      assert Map.has_key?(result2, :strategy_improvements)
      assert result2.strategy_improvements.applied_optimizations >= 1

      # Verify L3 generated recommendations
      l3_insights = result2.l3_insights
      assert Map.has_key?(l3_insights, :performance_prediction)
      assert Map.has_key?(l3_insights, :optimization_opportunities)
      assert length(l3_insights.optimization_opportunities) >= 1

      GenServer.stop(pipeline)
    end
  end

  describe "registry-specific integration scenarios" do
    test "handles ARES registry data format" do
      ares_entities = [
        %{
          "ico" => "25596641",
          "name" => "Google Czech Republic s.r.o.",
          "registry" => "ares",
          "raw_html" => @simulated_ares_html
        }
      ]

      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          ares_entities,
          :ares
        )

      # Should correctly parse ARES HTML
      entity = List.first(result.entities)
      assert entity.l1_results.html_analysis.page_type == :ares
      assert entity.l1_results.html_analysis.extraction_success == true

      # Should extract all expected fields
      extracted_data = entity.l1_results.extracted_data
      assert extracted_data["name"] == "Google Czech Republic s.r.o."
      assert extracted_data["ico"] == "25596641"
      assert extracted_data["dic"] == "CZ25596641"
      assert extracted_data["legal_form"] == "Společnost s ručením omezeným"

      GenServer.stop(pipeline)
    end

    test "handles Justice.cz registry data format" do
      justice_entities = [
        %{
          "ico" => "45274649",
          "name" => "Bohemia Interactive a.s.",
          "registry" => "justice",
          "management" => [
            %{"name" => "Marek Španěl", "position" => "předseda představenstva"},
            %{"name" => "Milan Pospíšil", "position" => "člen představenstva"}
          ]
        }
      ]

      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          justice_entities,
          :justice
        )

      # Should process management relationships
      entity = List.first(result.entities)
      # Two management relationships
      assert entity.l2_results.relationships >= 2

      # Should identify management patterns
      management_rels =
        Enum.filter(entity.l2_results.relationship_details, fn rel ->
          rel.type == :management
        end)

      assert length(management_rels) == 2

      GenServer.stop(pipeline)
    end

    test "handles CUZK registry data format" do
      cuzk_entities = [
        %{
          "ico" => "11223344",
          "name" => "CUZK Test Property Owner a.s.",
          "registry" => "cuzk",
          "properties" => [
            %{"address" => "Praha 1, Václavské náměstí", "value" => 50_000_000},
            %{"address" => "Brno, Česká 12", "value" => 15_000_000}
          ]
        }
      ]

      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          cuzk_entities,
          :cuzk
        )

      # Should process property relationships
      entity = List.first(result.entities)
      assert Map.has_key?(entity.l2_results, :property_analysis)
      assert entity.l2_results.property_analysis.total_value >= 65_000_000
      assert entity.l2_results.property_analysis.property_count == 2

      GenServer.stop(pipeline)
    end
  end

  describe "performance and scalability integration" do
    test "handles batch processing efficiently" do
      # Create larger dataset for performance testing
      large_dataset =
        for i <- 1..50 do
          %{
            "ico" => "#{i}" |> String.pad_leading(8, "0"),
            "name" => "Test Company #{i} s.r.o.",
            "dic" => "CZ#{i}" |> String.pad_leading(10, "0"),
            "legal_form" => "s.r.o.",
            "registry" => Enum.random(["ares", "justice", "cuzk"])
          }
        end ++ @real_company_data

      {:ok, pipeline} =
        PrismaticCzechAutocrawler.start_pipeline(
          batch_size: 20,
          enable_l3_optimization: true
        )

      start_time = System.monotonic_time()

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          large_dataset,
          :mixed,
          timeout: 60_000
        )

      end_time = System.monotonic_time()
      duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Performance assertions
      # 50 generated + 3 real
      assert result.processed == 53
      # Should complete within timeout
      assert duration_ms < 60_000
      assert result.duration_ms < 60_000

      # Throughput should be reasonable
      throughput = result.processed / (duration_ms / 1000.0)
      # At least 1 entity per second
      assert throughput >= 1.0

      # Should maintain quality with large dataset
      quality_ratio = result.indexed / result.processed
      # At least 60% should pass quality threshold
      assert quality_ratio >= 0.6

      GenServer.stop(pipeline)
    end

    test "demonstrates memory efficiency with streaming" do
      # Monitor memory usage during processing
      initial_memory = :erlang.memory(:total)

      large_dataset =
        for i <- 1..100 do
          # Add some larger data to stress test memory
          %{
            "ico" => "#{i}" |> String.pad_leading(8, "0"),
            "name" => "Large Company #{i} s.r.o.",
            "description" => String.duplicate("Large description text. ", 100),
            "large_metadata" => Enum.into(1..100, %{}, fn j -> {"field_#{j}", "value_#{j}"} end),
            "registry" => "ares"
          }
        end

      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline(batch_size: 10)

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          large_dataset,
          :ares,
          stream: true,
          timeout: 120_000
        )

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Should process all entities
      assert result.processed == 100

      # Memory growth should be bounded (< 100MB increase)
      assert memory_growth < 100 * 1024 * 1024

      # Should demonstrate streaming behavior
      assert Map.has_key?(result, :streaming_stats)
      assert result.streaming_stats.batches_processed >= 10

      GenServer.stop(pipeline)
    end
  end

  describe "error handling and resilience integration" do
    test "recovers from processing errors gracefully" do
      problematic_data =
        @real_company_data ++
          [
            # Data that will cause L1 validation errors
            %{"ico" => "invalid_ico", "name" => nil},
            # Data that will cause L2 resolution errors
            %{"ico" => "12345678", "name" => "Error Company", "circular_ref" => true},
            # Data that will timeout
            %{"ico" => "99999999", "name" => "Timeout Company", "force_timeout" => true}
          ]

      {:ok, pipeline} =
        PrismaticCzechAutocrawler.start_pipeline(
          error_strategy: :continue_on_error,
          timeout: 10_000
        )

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          problematic_data,
          :mixed
        )

      # Should process what it can
      # At least the real companies
      assert result.processed >= 3
      # Should report errors
      assert result.errors >= 1

      # Should have error details
      assert Map.has_key?(result, :error_details)
      assert Map.has_key?(result, :recovery_actions)

      # Should continue processing despite errors
      # At least 50% success rate
      assert result.success_rate >= 0.5

      GenServer.stop(pipeline)
    end

    test "handles network and registry failures" do
      # Simulate registry unavailability
      registry_down_data = [
        %{
          "ico" => "12345678",
          "name" => "Registry Down Test",
          "registry" => "unavailable_registry",
          "simulate_failure" => true
        }
      ]

      {:ok, pipeline} =
        PrismaticCzechAutocrawler.start_pipeline(
          retry_attempts: 3,
          fallback_strategy: :cached_data
        )

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          registry_down_data,
          :ares
        )

      # Should attempt retries and fallback
      assert Map.has_key?(result, :retry_stats)
      assert result.retry_stats.total_retries >= 1
      assert Map.has_key?(result, :fallback_usage)

      GenServer.stop(pipeline)
    end
  end

  describe "command interface integration" do
    test "executes commands through AIAD interface" do
      # Test discovery command
      assert {:ok, discovery_result} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "discovery",
                 "sources" => ["ares"],
                 "batch_size" => 5,
                 "test_data" => @real_company_data
               })

      assert discovery_result.mode == "discovery"
      assert discovery_result.entities_discovered >= 3
      assert discovery_result.processing_time_ms < 30_000

      # Test validation command
      assert {:ok, validation_result} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "validation",
                 "entities" => @real_company_data,
                 "quality_threshold" => 0.8
               })

      assert validation_result.mode == "validation"
      assert validation_result.entities_validated == 3
      assert validation_result.quality_summary.average_score >= 0.7

      # Test enrichment command
      assert {:ok, enrichment_result} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "enrichment",
                 "target_entities" => ["25596641", "27082440"],
                 "enrichment_sources" => ["all"]
               })

      assert enrichment_result.mode == "enrichment"
      assert enrichment_result.entities_enriched >= 2
      assert Map.has_key?(enrichment_result, :enrichment_details)
    end

    test "handles invalid command parameters" do
      # Test invalid mode
      assert {:error, error_msg} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "invalid_mode"
               })

      assert error_msg =~ "Invalid mode"

      # Test missing required parameters
      assert {:error, error_msg} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "discovery"
                 # Missing sources
               })

      assert error_msg =~ "Missing required parameter"

      # Test invalid batch size
      assert {:error, error_msg} =
               PrismaticCzechAutocrawler.execute_command(%{
                 "mode" => "discovery",
                 "sources" => ["ares"],
                 "batch_size" => -1
               })

      assert error_msg =~ "Invalid batch_size"
    end
  end

  describe "data consistency and integrity" do
    test "maintains data integrity throughout pipeline" do
      {:ok, pipeline} =
        PrismaticCzechAutocrawler.start_pipeline(
          enable_integrity_checks: true,
          checksum_validation: true
        )

      # Add checksums to test data
      test_data_with_checksums =
        Enum.map(@real_company_data, fn entity ->
          checksum = :erlang.phash2(entity) |> to_string()
          Map.put(entity, "checksum", checksum)
        end)

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          test_data_with_checksums,
          :ares
        )

      # Verify data integrity
      assert result.integrity_check.passed == true
      assert result.integrity_check.checksum_mismatches == 0
      assert result.integrity_check.data_corruption_detected == false

      # Verify entity traceability
      for entity <- result.entities do
        assert Map.has_key?(entity, :processing_trace)
        assert Map.has_key?(entity, :data_lineage)

        # Each stage should be traceable
        trace = entity.processing_trace
        assert Map.has_key?(trace, :l1_processing_time)
        assert Map.has_key?(trace, :l2_processing_time)
        assert Map.has_key?(trace, :quality_assessment_time)
      end

      GenServer.stop(pipeline)
    end

    test "validates cross-layer data consistency" do
      {:ok, pipeline} = PrismaticCzechAutocrawler.start_pipeline()

      {:ok, result} =
        PrismaticCzechAutocrawler.process_entities_full(
          pipeline,
          @real_company_data,
          :ares
        )

      # Check consistency between layers
      for entity <- result.entities do
        l1_ico = entity.l1_results.extracted_data["ico"]
        l2_ico = entity.l2_results.resolved_entity["ico"]

        if l1_ico && l2_ico do
          assert l1_ico == l2_ico, "IČO mismatch between L1 and L2 for entity"
        end

        # Quality scores should be consistent
        l1_quality = entity.l1_results.overall_score
        final_quality = entity.quality_assessment.overall_score

        # Final quality should consider all layers
        # Allow small improvements
        assert final_quality <= l1_quality + 0.1
      end

      GenServer.stop(pipeline)
    end
  end
end
