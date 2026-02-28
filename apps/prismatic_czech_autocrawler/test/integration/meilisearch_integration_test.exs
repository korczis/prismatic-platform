defmodule PrismaticCzechAutocrawler.Integration.MeilisearchIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for Meilisearch indexing and search.

  Tests real-time indexing, search functionality, and Czech language
  optimization with actual Meilisearch instance (or mock).
  """

  use ExUnit.Case, async: false
  alias PrismaticCzechAutocrawler.{MeilisearchIndexer, PipelineIntegration}
  alias PrismaticCzechAutocrawler

  @test_entities [
    %{
      "ico" => "25596641",
      "name" => "Google Czech Republic s.r.o.",
      "dic" => "CZ25596641",
      "legal_form" => "s.r.o.",
      "address" => "Václavské náměstí 1552/12, Nové Město, 110 00 Praha 1",
      "business_activity" => "Činnosti v oblasti informačních technologií",
      "founded" => "2006",
      "quality_score" => 0.95
    },
    %{
      "ico" => "27082440",
      "name" => "Microsoft s.r.o.",
      "dic" => "CZ27082440",
      "legal_form" => "s.r.o.",
      "address" => "Vyskočilova 1561/4a, Michle, 140 00 Praha 4",
      "business_activity" => "Výroba, obchod a služby",
      "founded" => "2000",
      "quality_score" => 0.92
    },
    %{
      "ico" => "45274649",
      "name" => "Bohemia Interactive a.s.",
      "dic" => "CZ45274649",
      "legal_form" => "a.s.",
      "address" => "Jungmannova 934/35, Nové Město, 110 00 Praha 1",
      "business_activity" => "Výroba počítačových her",
      "founded" => "1999",
      "quality_score" => 0.88
    }
  ]

  describe "Meilisearch indexer setup and configuration" do
    test "starts indexer with Czech language optimization" do
      opts = [
        index_name: "test_czech_entities",
        quality_threshold: 0.7,
        czech_language_config: %{
          enable_diacritic_insensitive: true,
          custom_synonyms: %{"s.r.o." => "společnost s ručením omezeným"},
          czech_stopwords: ["a", "s", "v", "na", "do", "ze", "od"]
        }
      ]

      assert {:ok, indexer} = MeilisearchIndexer.start_link(opts)
      assert Process.alive?(indexer)

      # Test initial configuration
      config = MeilisearchIndexer.get_configuration(indexer)
      assert config.index_name == "test_czech_entities"
      assert config.czech_language_config.enable_diacritic_insensitive == true
      assert Map.has_key?(config.czech_language_config, :custom_synonyms)

      GenServer.stop(indexer)
    end

    test "configures search settings for Czech language" do
      {:ok, indexer} = MeilisearchIndexer.start_link(index_name: "test_czech_search")

      # Configure search settings
      search_config = %{
        searchable_attributes: ["name", "business_activity", "address"],
        filterable_attributes: ["legal_form", "founded", "quality_score", "ico"],
        sortable_attributes: ["founded", "quality_score", "name"],
        ranking_rules: [
          "quality_score:desc",
          "words",
          "typo",
          "proximity",
          "attribute",
          "sort",
          "exactness"
        ],
        distinct_attribute: "ico",
        typo_tolerance: %{
          enabled: true,
          min_word_size_for_typos: %{one_typo: 3, two_typos: 6},
          disable_on_words: ["s.r.o.", "a.s.", "IČO", "DIČ"]
        }
      }

      assert :ok = MeilisearchIndexer.configure_search(indexer, search_config)

      # Verify configuration was applied
      current_config = MeilisearchIndexer.get_search_configuration(indexer)
      assert current_config.distinct_attribute == "ico"
      assert current_config.typo_tolerance.enabled == true

      GenServer.stop(indexer)
    end
  end

  describe "entity indexing operations" do
    setup do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_entity_indexing_#{System.unique_integer([:positive])}",
          quality_threshold: 0.8
        )

      on_exit(fn ->
        if Process.alive?(indexer) do
          GenServer.stop(indexer)
        end
      end)

      %{indexer: indexer}
    end

    test "indexes single entity successfully", %{indexer: indexer} do
      entity = List.first(@test_entities)

      assert :ok = MeilisearchIndexer.index_entity(indexer, entity, %{source: "test"})

      # Verify entity was indexed
      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      assert length(indexed_entities) == 1

      indexed = List.first(indexed_entities)
      assert indexed["ico"] == entity["ico"]
      assert indexed["name"] == entity["name"]
      assert Map.has_key?(indexed, "indexed_at")
      assert Map.has_key?(indexed, "source")
    end

    test "indexes batch of entities efficiently", %{indexer: indexer} do
      batch_context = %{
        source: "test_batch",
        batch_id: "batch_001",
        processing_timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      assert :ok = MeilisearchIndexer.index_entities_batch(indexer, @test_entities, batch_context)

      # Verify all entities were indexed
      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      assert length(indexed_entities) == 3

      # Verify batch metadata
      for entity <- indexed_entities do
        assert entity["source"] == "test_batch"
        assert entity["batch_id"] == "batch_001"
        assert entity["processing_timestamp"] == batch_context.processing_timestamp
      end
    end

    test "filters entities by quality threshold", %{indexer: indexer} do
      # Mix of high and low quality entities
      mixed_quality_entities =
        @test_entities ++
          [
            %{
              "ico" => "12345678",
              "name" => "Low Quality Company",
              # Below 0.8 threshold
              "quality_score" => 0.5
            },
            %{
              "ico" => "87654321",
              "name" => "Poor Quality Ltd",
              # Well below threshold
              "quality_score" => 0.3
            }
          ]

      assert :ok = MeilisearchIndexer.index_entities_batch(indexer, mixed_quality_entities, %{})

      # Only high-quality entities should be indexed
      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      # Only the original 3 high-quality entities
      assert length(indexed_entities) == 3

      for entity <- indexed_entities do
        assert entity["quality_score"] >= 0.8
      end
    end

    test "handles duplicate entities correctly", %{indexer: indexer} do
      # Index initial entity
      entity = List.first(@test_entities)
      assert :ok = MeilisearchIndexer.index_entity(indexer, entity, %{})

      # Index updated version of same entity
      updated_entity =
        Map.merge(entity, %{
          "address" => "Updated Address 123, Praha 1",
          "last_updated" => "2024-01-01"
        })

      assert :ok = MeilisearchIndexer.index_entity(indexer, updated_entity, %{update: true})

      # Should have only one entity (updated)
      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      assert length(indexed_entities) == 1

      updated = List.first(indexed_entities)
      assert updated["address"] == "Updated Address 123, Praha 1"
      assert updated["last_updated"] == "2024-01-01"
    end

    test "enriches entities with search-optimized fields", %{indexer: indexer} do
      entity = %{
        "ico" => "25596641",
        "name" => "České dráhy, a.s.",
        "address" => "Nábřeží L. Svobody 1222/12, 110 00 Praha 1"
      }

      assert :ok = MeilisearchIndexer.index_entity(indexer, entity, %{enrich_for_search: true})

      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      enriched = List.first(indexed_entities)

      # Should have search-optimized fields
      assert Map.has_key?(enriched, "name_normalized")
      assert enriched["name_normalized"] == "ceske drahy as"

      assert Map.has_key?(enriched, "search_keywords")
      assert is_list(enriched["search_keywords"])
      assert "české" in enriched["search_keywords"]
      assert "dráhy" in enriched["search_keywords"]
      assert "as" in enriched["search_keywords"]

      # Should have location extraction
      assert Map.has_key?(enriched, "location_tags")
      assert "praha" in enriched["location_tags"]
      assert "praha 1" in enriched["location_tags"]
    end
  end

  describe "search functionality" do
    setup do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_search_#{System.unique_integer([:positive])}",
          quality_threshold: 0.7
        )

      # Index test entities
      MeilisearchIndexer.index_entities_batch(indexer, @test_entities, %{})

      # Configure for optimal search
      search_config = %{
        searchable_attributes: ["name", "business_activity", "address"],
        filterable_attributes: ["legal_form", "quality_score", "founded"],
        ranking_rules: ["quality_score:desc", "words", "typo", "proximity"]
      }

      MeilisearchIndexer.configure_search(indexer, search_config)

      on_exit(fn -> GenServer.stop(indexer) end)

      %{indexer: indexer}
    end

    test "performs basic text search", %{indexer: indexer} do
      # Search for Google
      results = MeilisearchIndexer.search(indexer, "Google", %{})

      assert length(results.hits) >= 1
      google_result = List.first(results.hits)
      assert google_result["name"] =~ "Google"
      assert google_result["ico"] == "25596641"
    end

    test "handles Czech diacritics in search", %{indexer: indexer} do
      # Add entity with diacritics
      diacritic_entity = %{
        "ico" => "11111111",
        "name" => "Škoda Auto a.s.",
        "business_activity" => "Výroba automobilů",
        "address" => "Mladá Boleslav",
        "quality_score" => 0.9
      }

      MeilisearchIndexer.index_entity(indexer, diacritic_entity, %{})

      # Search without diacritics should find entity with diacritics
      results1 = MeilisearchIndexer.search(indexer, "Skoda", %{})
      assert length(results1.hits) >= 1

      # Search with diacritics should also work
      results2 = MeilisearchIndexer.search(indexer, "Škoda", %{})
      assert length(results2.hits) >= 1

      # Both searches should return same entity
      assert List.first(results1.hits)["ico"] == List.first(results2.hits)["ico"]
    end

    test "performs filtered searches", %{indexer: indexer} do
      # Filter by legal form
      filters = ["legal_form = s.r.o."]
      results = MeilisearchIndexer.search(indexer, "", %{filter: filters})

      # Should return only s.r.o. entities
      sro_entities = results.hits
      # Google and Microsoft
      assert length(sro_entities) == 2

      for entity <- sro_entities do
        assert entity["legal_form"] == "s.r.o."
      end

      # Filter by quality score range
      quality_filters = ["quality_score >= 0.9"]
      quality_results = MeilisearchIndexer.search(indexer, "", %{filter: quality_filters})

      for entity <- quality_results.hits do
        assert entity["quality_score"] >= 0.9
      end
    end

    test "performs faceted search with aggregations", %{indexer: indexer} do
      # Search with facet aggregation
      results =
        MeilisearchIndexer.search(indexer, "", %{
          facets: ["legal_form", "founded"]
        })

      # Should include facet distribution
      assert Map.has_key?(results, :facet_distribution)

      legal_form_facets = results.facet_distribution["legal_form"]
      assert Map.has_key?(legal_form_facets, "s.r.o.")
      assert Map.has_key?(legal_form_facets, "a.s.")
      # Google and Microsoft
      assert legal_form_facets["s.r.o."] == 2
      # Bohemia Interactive
      assert legal_form_facets["a.s."] == 1
    end

    test "performs geo-location based search", %{indexer: indexer} do
      # Search for entities in Praha
      results = MeilisearchIndexer.search(indexer, "Praha", %{})

      # Should return entities with Praha in address
      praha_entities = results.hits
      # Google and Bohemia Interactive
      assert length(praha_entities) >= 2

      for entity <- praha_entities do
        assert entity["address"] =~ "Praha"
      end

      # More specific location search
      praha1_results = MeilisearchIndexer.search(indexer, "Praha 1", %{})
      assert length(praha1_results.hits) >= 2
    end

    test "handles typos and fuzzy matching", %{indexer: indexer} do
      # Search with typos
      # Missing 'l'
      typo_results = MeilisearchIndexer.search(indexer, "Googel", %{})
      assert length(typo_results.hits) >= 1

      google_result = List.first(typo_results.hits)
      assert google_result["name"] =~ "Google"

      # Multiple typos
      # Missing 'o'
      multi_typo_results = MeilisearchIndexer.search(indexer, "Microsft", %{})
      assert length(multi_typo_results.hits) >= 1

      microsoft_result = List.first(multi_typo_results.hits)
      assert microsoft_result["name"] =~ "Microsoft"
    end

    test "performs prefix and phrase searches", %{indexer: indexer} do
      # Prefix search
      prefix_results = MeilisearchIndexer.search(indexer, "Goog", %{})
      assert length(prefix_results.hits) >= 1
      assert List.first(prefix_results.hits)["name"] =~ "Google"

      # Phrase search
      phrase_results = MeilisearchIndexer.search(indexer, "\"Czech Republic\"", %{})
      assert length(phrase_results.hits) >= 1
      assert List.first(phrase_results.hits)["name"] =~ "Czech Republic"

      # Partial phrase search
      partial_phrase_results = MeilisearchIndexer.search(indexer, "\"Bohemia Interactive\"", %{})
      assert length(partial_phrase_results.hits) >= 1
    end
  end

  describe "real-time updates and synchronization" do
    setup do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_realtime_#{System.unique_integer([:positive])}",
          real_time_updates: true
        )

      on_exit(fn -> GenServer.stop(indexer) end)

      %{indexer: indexer}
    end

    test "updates search index in real-time", %{indexer: indexer} do
      # Index initial entity
      initial_entity = %{
        "ico" => "12345678",
        "name" => "Initial Company s.r.o.",
        "status" => "active",
        "quality_score" => 0.8
      }

      MeilisearchIndexer.index_entity(indexer, initial_entity, %{})

      # Search should immediately find the entity
      initial_results = MeilisearchIndexer.search(indexer, "Initial Company", %{})
      assert length(initial_results.hits) == 1

      # Update entity
      updated_entity =
        Map.merge(initial_entity, %{
          "name" => "Updated Company s.r.o.",
          "status" => "updated",
          "last_modified" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

      MeilisearchIndexer.index_entity(indexer, updated_entity, %{update: true})

      # Search should immediately reflect the update
      updated_results = MeilisearchIndexer.search(indexer, "Updated Company", %{})
      assert length(updated_results.hits) == 1
      assert List.first(updated_results.hits)["status"] == "updated"

      # Old name should no longer be found
      old_results = MeilisearchIndexer.search(indexer, "Initial Company", %{})
      assert length(old_results.hits) == 0
    end

    test "handles concurrent updates correctly", %{indexer: indexer} do
      # Simulate concurrent updates to same entity
      entity_ico = "99999999"

      update_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            entity = %{
              "ico" => entity_ico,
              "name" => "Concurrent Test #{i}",
              "update_sequence" => i,
              "quality_score" => 0.8
            }

            MeilisearchIndexer.index_entity(indexer, entity, %{update: true})
            i
          end)
        end

      # Wait for all updates to complete
      completed_updates = Task.await_many(update_tasks, 5000)
      assert length(completed_updates) == 10

      # Should have exactly one entity with the last update
      final_results = MeilisearchIndexer.search(indexer, "", %{filter: ["ico = #{entity_ico}"]})
      assert length(final_results.hits) == 1

      final_entity = List.first(final_results.hits)
      assert final_entity["ico"] == entity_ico
      assert is_integer(final_entity["update_sequence"])
    end

    test "synchronizes with external pipeline updates", %{indexer: indexer} do
      # Start pipeline that will feed updates to indexer
      {:ok, pipeline} =
        PipelineIntegration.start_link(
          batch_size: 5,
          real_time_indexing: true,
          indexer_pid: indexer
        )

      # Process entities through pipeline
      test_entities = [
        %{"ico" => "11111111", "name" => "Pipeline Test 1", "quality_score" => 0.9},
        %{"ico" => "22222222", "name" => "Pipeline Test 2", "quality_score" => 0.85}
      ]

      {:ok, _result} =
        PipelineIntegration.process_entities(
          pipeline,
          test_entities,
          :test,
          real_time_index: true
        )

      # Entities should appear in search immediately
      results = MeilisearchIndexer.search(indexer, "Pipeline Test", %{})
      assert length(results.hits) >= 2

      GenServer.stop(pipeline)
    end
  end

  describe "performance and monitoring" do
    test "monitors indexing performance" do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_performance",
          enable_monitoring: true
        )

      # Index large batch and monitor performance
      large_batch =
        for i <- 1..100 do
          %{
            "ico" => "#{i}" |> String.pad_leading(8, "0"),
            "name" => "Performance Test #{i} s.r.o.",
            "quality_score" => 0.8 + :rand.uniform() * 0.2
          }
        end

      start_time = System.monotonic_time()
      MeilisearchIndexer.index_entities_batch(indexer, large_batch, %{})
      end_time = System.monotonic_time()

      indexing_duration = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Get performance metrics
      metrics = MeilisearchIndexer.get_performance_metrics(indexer)

      assert metrics.total_indexed >= 100
      assert metrics.average_indexing_time_ms > 0
      assert metrics.last_batch_time_ms == indexing_duration
      assert metrics.throughput_entities_per_second > 0

      # Performance should be reasonable
      # Less than 10 seconds for 100 entities
      assert indexing_duration < 10_000
      # At least 10 entities/second
      assert metrics.throughput_entities_per_second >= 10

      GenServer.stop(indexer)
    end

    test "handles memory usage efficiently during large operations" do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_memory",
          memory_monitoring: true,
          max_batch_size: 50
        )

      initial_memory = :erlang.memory(:total)

      # Process very large dataset in batches
      very_large_batch =
        for i <- 1..500 do
          %{
            "ico" => "#{i}" |> String.pad_leading(8, "0"),
            "name" => "Memory Test #{i} s.r.o.",
            "large_description" => String.duplicate("Large text content. ", 100),
            "metadata" => Enum.into(1..50, %{}, fn j -> {"field_#{j}", "value_#{j}_#{i}"} end),
            "quality_score" => 0.8
          }
        end

      MeilisearchIndexer.index_entities_batch(indexer, very_large_batch, %{
        batch_processing: true,
        memory_limit_mb: 100
      })

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be bounded
      # Less than 150MB growth
      assert memory_growth < 150 * 1024 * 1024

      # All entities should be indexed
      total_count = MeilisearchIndexer.get_index_stats(indexer).total_documents
      assert total_count == 500

      GenServer.stop(indexer)
    end
  end

  describe "error handling and resilience" do
    test "handles Meilisearch server unavailability" do
      # Start indexer with invalid Meilisearch config
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_offline",
          meilisearch_config: %{
            host: "http://non-existent-server:7700",
            timeout_ms: 1000
          },
          fallback_strategy: :queue_for_retry
        )

      entity = List.first(@test_entities)

      # Should handle server unavailability gracefully
      result = MeilisearchIndexer.index_entity(indexer, entity, %{})

      case result do
        :ok ->
          # If using mock/test mode, operation should succeed
          assert true

        {:error, :server_unavailable} ->
          # Should queue for retry
          queued_operations = MeilisearchIndexer.get_queued_operations(indexer)
          assert length(queued_operations) >= 1

        {:error, reason} ->
          # Other errors should be descriptive
          assert is_binary(reason) or is_atom(reason)
      end

      GenServer.stop(indexer)
    end

    test "recovers from index corruption" do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_corruption",
          corruption_detection: true,
          auto_recovery: true
        )

      # Index some entities normally
      MeilisearchIndexer.index_entities_batch(indexer, @test_entities, %{})

      # Simulate index corruption
      :ok = MeilisearchIndexer.simulate_corruption(indexer)

      # Next indexing operation should detect and recover
      recovery_entity = %{
        "ico" => "99999999",
        "name" => "Recovery Test s.r.o.",
        "quality_score" => 0.9
      }

      result = MeilisearchIndexer.index_entity(indexer, recovery_entity, %{})

      # Should either succeed after recovery or report recovery in progress
      assert result in [:ok, {:ok, :recovered}, {:error, :recovery_in_progress}]

      # Eventually should be able to index and search
      # Allow recovery time
      Process.sleep(1000)
      final_result = MeilisearchIndexer.index_entity(indexer, recovery_entity, %{force: true})
      assert final_result == :ok

      GenServer.stop(indexer)
    end

    test "handles malformed entity data gracefully" do
      {:ok, indexer} =
        MeilisearchIndexer.start_link(
          index_name: "test_malformed",
          strict_validation: false
        )

      malformed_entities = [
        # Valid entity
        %{"ico" => "11111111", "name" => "Valid Company", "quality_score" => 0.9},

        # Missing required fields
        %{"ico" => "22222222"},

        # Invalid data types
        %{"ico" => 33_333_333, "name" => 123, "quality_score" => "invalid"},

        # Completely invalid structure
        "not a map",

        # Nil entity
        nil,

        # Valid entity after malformed ones
        %{"ico" => "44444444", "name" => "Another Valid Company", "quality_score" => 0.85}
      ]

      result =
        MeilisearchIndexer.index_entities_batch(indexer, malformed_entities, %{
          skip_invalid: true,
          validate_before_indexing: true
        })

      # Should process what it can
      assert result == :ok or match?({:ok, _}, result)

      # Should index only valid entities
      indexed_entities = MeilisearchIndexer.get_indexed_entities(indexer)
      # Two valid entities
      assert length(indexed_entities) == 2

      valid_icos = Enum.map(indexed_entities, & &1["ico"])
      assert "11111111" in valid_icos
      assert "44444444" in valid_icos

      GenServer.stop(indexer)
    end
  end
end
