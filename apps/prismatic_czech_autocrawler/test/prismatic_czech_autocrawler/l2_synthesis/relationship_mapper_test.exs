defmodule PrismaticCzechAutocrawler.L2Synthesis.RelationshipMapperTest do
  @moduledoc """
  Comprehensive test suite for business relationship mapping and analysis.

  Tests discovery and mapping of business relationships including ownership,
  management, partnerships, and subsidiaries in Czech business entities.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L2Synthesis.RelationshipMapper

  describe "map_relationships/2" do
    test "maps direct ownership relationships" do
      entity = %{
        "ico" => "12345678",
        "name" => "Parent Company a.s.",
        "shareholders" => [
          %{
            "name" => "John Doe",
            "ico" => nil,
            "share_percentage" => 60.0,
            "type" => "individual"
          },
          %{
            "name" => "Subsidiary Holding s.r.o.",
            "ico" => "87654321",
            "share_percentage" => 40.0,
            "type" => "legal_entity"
          }
        ],
        "subsidiaries" => [
          %{
            "name" => "Child Company s.r.o.",
            "ico" => "11111111",
            "ownership_percentage" => 100.0
          }
        ]
      }

      opts = %{
        depth: 1,
        types: [:ownership, :management]
      }

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      assert %{
               relationships: relationships,
               network_stats: stats,
               entity_graph: graph
             } = result

      # Should find ownership relationships
      ownership_rels = Enum.filter(relationships, &(&1.type == :ownership))
      assert length(ownership_rels) >= 2

      # Should find shareholder relationship
      shareholder_rel =
        Enum.find(ownership_rels, fn rel ->
          rel.target_entity["name"] == "Subsidiary Holding s.r.o."
        end)

      assert shareholder_rel.direction == :inbound
      # 40% ownership
      assert shareholder_rel.strength == 0.4

      # Should find subsidiary relationship
      subsidiary_rel =
        Enum.find(ownership_rels, fn rel ->
          rel.target_entity["name"] == "Child Company s.r.o."
        end)

      assert subsidiary_rel.direction == :outbound
      # 100% ownership
      assert subsidiary_rel.strength == 1.0

      # Network stats should be populated
      assert stats.total_entities >= 3
      assert stats.relationship_count >= 2
      assert stats.network_density > 0.0
    end

    test "maps management relationships" do
      entity = %{
        "ico" => "25596641",
        "name" => "Management Test s.r.o.",
        "management" => [
          %{
            "name" => "Jane Smith",
            "position" => "Executive Director",
            "ico" => nil,
            "since" => "2020-01-01"
          },
          %{
            "name" => "Corporate Manager a.s.",
            "position" => "Board Member",
            "ico" => "99999999",
            "since" => "2019-06-15"
          }
        ],
        "board_members" => [
          %{
            "name" => "Board Chair",
            "position" => "Chairman",
            "ico" => nil
          }
        ]
      }

      opts = %{types: [:management]}

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      management_rels = Enum.filter(result.relationships, &(&1.type == :management))
      assert length(management_rels) >= 3

      # Find executive director relationship
      exec_rel =
        Enum.find(management_rels, fn rel ->
          rel.target_entity["name"] == "Jane Smith" and rel.position == "Executive Director"
        end)

      assert exec_rel.direction == :inbound
      assert exec_rel.since == "2020-01-01"

      # Find corporate manager relationship
      corp_rel =
        Enum.find(management_rels, fn rel ->
          rel.target_entity["name"] == "Corporate Manager a.s."
        end)

      assert corp_rel.target_entity["ico"] == "99999999"
    end

    test "discovers multi-level relationships with depth > 1" do
      entity = %{
        "ico" => "12345678",
        "name" => "Root Company",
        "subsidiaries" => [
          %{
            "ico" => "11111111",
            "name" => "Level 1 Subsidiary",
            "ownership_percentage" => 75.0,
            "subsidiaries" => [
              %{
                "ico" => "22222222",
                "name" => "Level 2 Subsidiary",
                "ownership_percentage" => 50.0
              }
            ]
          }
        ]
      }

      opts = %{
        depth: 2,
        types: [:ownership]
      }

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Should find relationships at both levels
      level1_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "Level 1 Subsidiary"
        end)

      assert level1_rel.depth == 1
      assert level1_rel.strength == 0.75

      level2_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "Level 2 Subsidiary"
        end)

      assert level2_rel.depth == 2
      # 75% * 50%
      assert level2_rel.indirect_strength == 0.375

      # Network should span multiple levels
      assert result.network_stats.max_depth == 2
      assert result.network_stats.total_entities >= 3
    end

    test "maps partnership and business relationships" do
      entity = %{
        "ico" => "33333333",
        "name" => "Partnership Hub s.r.o.",
        "business_partners" => [
          %{
            "name" => "Strategic Partner a.s.",
            "ico" => "44444444",
            "partnership_type" => "strategic",
            "since" => "2020-01-01"
          },
          %{
            "name" => "Technology Partner s.r.o.",
            "ico" => "55555555",
            "partnership_type" => "technology",
            "contract_value" => 5_000_000
          }
        ],
        "suppliers" => [
          %{
            "name" => "Main Supplier Ltd.",
            "ico" => "66666666",
            "supply_category" => "materials",
            "annual_volume" => 2_000_000
          }
        ]
      }

      opts = %{types: [:partnership, :supplier]}

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Find partnership relationships
      partnership_rels = Enum.filter(result.relationships, &(&1.type == :partnership))
      assert length(partnership_rels) == 2

      strategic_rel =
        Enum.find(partnership_rels, fn rel ->
          rel.target_entity["name"] == "Strategic Partner a.s."
        end)

      assert strategic_rel.subtype == "strategic"
      assert strategic_rel.since == "2020-01-01"

      # Find supplier relationships
      supplier_rels = Enum.filter(result.relationships, &(&1.type == :supplier))
      assert length(supplier_rels) == 1

      supplier_rel = List.first(supplier_rels)
      assert supplier_rel.target_entity["name"] == "Main Supplier Ltd."
      assert supplier_rel.metadata["annual_volume"] == 2_000_000
    end

    test "handles circular relationships correctly" do
      entity = %{
        "ico" => "11111111",
        "name" => "Company A",
        "shareholders" => [
          %{
            "name" => "Company B",
            "ico" => "22222222",
            "share_percentage" => 30.0,
            "type" => "legal_entity"
          }
        ]
      }

      # Simulate circular reference where Company B also owns Company A
      opts = %{
        depth: 3,
        detect_cycles: true,
        external_data: %{
          "22222222" => %{
            "name" => "Company B",
            "shareholders" => [
              %{
                "name" => "Company A",
                "ico" => "11111111",
                "share_percentage" => 25.0
              }
            ]
          }
        }
      }

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Should detect the circular relationship
      assert result.network_stats.cycles_detected >= 1
      assert Map.has_key?(result.network_stats, :cycle_paths)

      # Should handle it gracefully without infinite recursion
      assert length(result.relationships) >= 2
      assert result.network_stats.total_entities >= 2
    end

    test "calculates relationship strength correctly" do
      entity = %{
        "ico" => "12345678",
        "name" => "Test Company",
        "shareholders" => [
          %{
            "name" => "Major Shareholder",
            "share_percentage" => 80.0,
            "type" => "legal_entity"
          },
          %{
            "name" => "Minor Shareholder",
            "share_percentage" => 5.0,
            "type" => "individual"
          }
        ],
        "management" => [
          %{
            "name" => "CEO",
            "position" => "Chief Executive Officer"
          },
          %{
            "name" => "Regular Employee",
            "position" => "Assistant"
          }
        ]
      }

      opts = %{types: [:ownership, :management]}

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Major shareholder should have high strength
      major_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "Major Shareholder"
        end)

      assert major_rel.strength == 0.8

      # Minor shareholder should have low strength
      minor_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "Minor Shareholder"
        end)

      assert minor_rel.strength == 0.05

      # CEO should have high management strength
      ceo_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "CEO"
        end)

      assert ceo_rel.strength >= 0.8

      # Assistant should have lower management strength
      assistant_rel =
        Enum.find(result.relationships, fn rel ->
          rel.target_entity["name"] == "Regular Employee"
        end)

      assert assistant_rel.strength < 0.4
    end
  end

  describe "analyze_network_structure/1" do
    test "analyzes simple network structure" do
      relationships = [
        %{
          type: :ownership,
          source_entity: %{"ico" => "11111111", "name" => "Company A"},
          target_entity: %{"ico" => "22222222", "name" => "Company B"},
          strength: 0.8,
          direction: :outbound
        },
        %{
          type: :management,
          source_entity: %{"ico" => "22222222", "name" => "Company B"},
          target_entity: %{"ico" => "33333333", "name" => "Person C"},
          strength: 0.6,
          direction: :inbound
        }
      ]

      stats = RelationshipMapper.analyze_network_structure(relationships)

      assert stats.total_entities == 3
      assert stats.relationship_count == 2
      assert stats.network_density > 0.0
      assert stats.ownership_concentration >= 0.0
      assert Map.has_key?(stats, :centrality_scores)
    end

    test "identifies network clusters" do
      # Create a network with distinct clusters
      relationships = [
        # Cluster 1
        %{
          type: :ownership,
          source_entity: %{"ico" => "11111111"},
          target_entity: %{"ico" => "22222222"},
          strength: 0.9
        },
        %{
          type: :ownership,
          source_entity: %{"ico" => "22222222"},
          target_entity: %{"ico" => "33333333"},
          strength: 0.8
        },
        # Cluster 2 (separate)
        %{
          type: :partnership,
          source_entity: %{"ico" => "44444444"},
          target_entity: %{"ico" => "55555555"},
          strength: 0.7
        }
      ]

      stats = RelationshipMapper.analyze_network_structure(relationships)

      assert stats.clusters_detected >= 2
      assert Map.has_key?(stats, :cluster_assignments)
    end

    test "calculates centrality measures" do
      relationships = [
        # Star pattern with central hub
        %{source_entity: %{"ico" => "HUB"}, target_entity: %{"ico" => "A"}, strength: 0.8},
        %{source_entity: %{"ico" => "HUB"}, target_entity: %{"ico" => "B"}, strength: 0.7},
        %{source_entity: %{"ico" => "HUB"}, target_entity: %{"ico" => "C"}, strength: 0.6},
        %{source_entity: %{"ico" => "A"}, target_entity: %{"ico" => "D"}, strength: 0.5}
      ]

      stats = RelationshipMapper.analyze_network_structure(relationships)

      # Hub should have highest centrality
      hub_centrality = stats.centrality_scores["HUB"]
      assert hub_centrality >= 0.7

      # Peripheral nodes should have lower centrality
      peripheral_centrality = stats.centrality_scores["D"]
      assert peripheral_centrality < hub_centrality
    end
  end

  describe "extract_relationship_patterns/1" do
    test "identifies common ownership patterns" do
      relationships = [
        %{type: :ownership, strength: 0.51, subtype: "majority"},
        %{type: :ownership, strength: 1.0, subtype: "full"},
        %{type: :ownership, strength: 0.25, subtype: "minority"},
        %{type: :ownership, strength: 0.75, subtype: "majority"}
      ]

      patterns = RelationshipMapper.extract_relationship_patterns(relationships)

      assert patterns.ownership_patterns.majority_control >= 2
      assert patterns.ownership_patterns.full_control == 1
      assert patterns.ownership_patterns.minority_stakes == 1
      # Due to majority and full control
      assert patterns.dominance_level == :high
    end

    test "detects management concentration" do
      relationships = [
        %{type: :management, position: "CEO", target_entity: %{"name" => "Person A"}},
        %{type: :management, position: "CFO", target_entity: %{"name" => "Person A"}},
        %{type: :management, position: "CTO", target_entity: %{"name" => "Person B"}},
        %{type: :management, position: "Director", target_entity: %{"name" => "Person C"}}
      ]

      patterns = RelationshipMapper.extract_relationship_patterns(relationships)

      assert patterns.management_patterns.concentrated_control == true
      assert patterns.management_patterns.key_person_risk == :high
      assert "Person A" in patterns.management_patterns.power_concentration
    end

    test "identifies complex network structures" do
      # Multi-layered holding structure
      relationships = [
        %{type: :ownership, depth: 1, target_entity: %{"type" => "holding"}},
        %{type: :ownership, depth: 2, target_entity: %{"type" => "subsidiary"}},
        %{type: :ownership, depth: 3, target_entity: %{"type" => "subsidiary"}},
        %{type: :partnership, subtype: "strategic"},
        %{type: :supplier, metadata: %{"annual_volume" => 10_000_000}}
      ]

      patterns = RelationshipMapper.extract_relationship_patterns(relationships)

      assert patterns.structure_complexity == :high
      assert patterns.holding_structure == true
      assert patterns.vertical_integration >= 3
      assert patterns.strategic_alliances >= 1
    end
  end

  describe "validate_relationships/1" do
    test "validates relationship data integrity" do
      relationships = [
        %{
          type: :ownership,
          source_entity: %{"ico" => "12345678", "name" => "Valid Company"},
          target_entity: %{"ico" => "87654321", "name" => "Valid Target"},
          strength: 0.75,
          direction: :outbound,
          metadata: %{"verified" => true}
        },
        %{
          type: :ownership,
          # Invalid IČO
          source_entity: %{"ico" => "invalid"},
          # Missing name
          target_entity: %{"name" => ""},
          # Invalid strength > 1.0
          strength: 1.5,
          # Invalid direction
          direction: :unknown
        }
      ]

      result = RelationshipMapper.validate_relationships(relationships)

      assert result.valid_count == 1
      assert result.invalid_count == 1
      # Multiple errors in second relationship
      assert length(result.validation_errors) >= 3

      error_types = Enum.map(result.validation_errors, & &1.type)
      assert :invalid_ico in error_types
      assert :invalid_strength in error_types
      assert :invalid_direction in error_types
    end

    test "detects inconsistent relationship strengths" do
      # Shareholders with > 100% total ownership
      relationships = [
        %{
          type: :ownership,
          source_entity: %{"ico" => "COMPANY"},
          target_entity: %{"name" => "Shareholder A"},
          strength: 0.6,
          subtype: "shareholding"
        },
        %{
          type: :ownership,
          source_entity: %{"ico" => "COMPANY"},
          target_entity: %{"name" => "Shareholder B"},
          strength: 0.7,
          subtype: "shareholding"
        }
      ]

      result = RelationshipMapper.validate_relationships(relationships)

      assert result.consistency_warnings >= 1
      inconsistency = Enum.find(result.validation_errors, &(&1.type == :ownership_sum_exceeded))
      assert inconsistency.total_ownership == 1.3
    end
  end

  # Performance tests
  @tag :benchmark
  test "relationship mapping performance" do
    # Create entity with many relationships
    entity = %{
      "ico" => "12345678",
      "name" => "Performance Test Company",
      "shareholders" =>
        Enum.map(1..100, fn i ->
          %{
            "name" => "Shareholder #{i}",
            "ico" => "#{i}" |> String.pad_leading(8, "0"),
            "share_percentage" => 1.0,
            "type" => "legal_entity"
          }
        end),
      "subsidiaries" =>
        Enum.map(1..50, fn i ->
          %{
            "name" => "Subsidiary #{i}",
            "ico" => "SUB#{i}" |> String.pad_leading(8, "0"),
            "ownership_percentage" => 100.0
          }
        end)
    }

    opts = %{depth: 2, types: [:ownership]}

    start_time = System.monotonic_time()
    {:ok, _result} = RelationshipMapper.map_relationships(entity, opts)
    end_time = System.monotonic_time()

    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should map 150+ relationships in reasonable time
    assert duration < 5_000_000, "Relationship mapping took #{duration}μs for 150+ relationships"
  end

  # Property-based tests
  @tag :property
  property "relationship mapping properties" do
    entity_generator =
      StreamData.fixed_map(%{
        "ico" => StreamData.string(:alphanumeric, length: 8),
        "name" => StreamData.string(:printable, min_length: 5, max_length: 50),
        "shareholders" =>
          StreamData.list_of(
            StreamData.fixed_map(%{
              "name" => StreamData.string(:printable, min_length: 3, max_length: 30),
              "share_percentage" => StreamData.float(min: 0.1, max: 99.9)
            }),
            max_length: 10
          )
      })

    check all(entity <- entity_generator, max_runs: 20) do
      opts = %{depth: 1, types: [:ownership]}
      {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Basic structure validation
      assert is_map(result)
      assert Map.has_key?(result, :relationships)
      assert Map.has_key?(result, :network_stats)

      # Relationships should be valid
      assert is_list(result.relationships)

      for relationship <- result.relationships do
        assert is_map(relationship)
        assert Map.has_key?(relationship, :type)
        assert Map.has_key?(relationship, :source_entity)
        assert Map.has_key?(relationship, :target_entity)
        assert Map.has_key?(relationship, :strength)

        # Strength should be between 0.0 and 1.0
        assert relationship.strength >= 0.0 and relationship.strength <= 1.0
      end

      # Network stats should be valid
      assert is_map(result.network_stats)
      assert result.network_stats.total_entities >= 1
      assert result.network_stats.relationship_count == length(result.relationships)
    end
  end

  # Error handling tests
  describe "error handling" do
    test "handles entity with no relationship data" do
      entity = %{
        "ico" => "12345678",
        "name" => "Isolated Company"
      }

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, %{})

      assert result.relationships == []
      assert result.network_stats.total_entities == 1
      assert result.network_stats.relationship_count == 0
    end

    test "handles invalid depth parameter" do
      entity = %{"ico" => "12345678", "name" => "Test"}

      assert {:error, reason} = RelationshipMapper.map_relationships(entity, %{depth: -1})
      assert reason =~ "Invalid depth"

      assert {:error, reason} = RelationshipMapper.map_relationships(entity, %{depth: 100})
      assert reason =~ "Depth too large"
    end

    test "handles malformed relationship data" do
      entity = %{
        "ico" => "12345678",
        "name" => "Test Company",
        "shareholders" => [
          # Empty shareholder
          %{},
          %{"name" => "Valid Shareholder", "share_percentage" => 50.0},
          # Nil shareholder
          nil,
          # String instead of map
          "invalid"
        ]
      }

      opts = %{skip_malformed: true}

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Should process only the valid shareholder
      assert length(result.relationships) == 1
      assert result.network_stats.malformed_relationships >= 2
    end

    test "prevents infinite recursion with cycle detection" do
      # Entity that references itself in complex way
      entity = %{
        "ico" => "12345678",
        "name" => "Self Referencing Company",
        "subsidiaries" => [
          %{
            # References itself
            "ico" => "12345678",
            "name" => "Self Reference",
            "ownership_percentage" => 100.0
          }
        ]
      }

      opts = %{depth: 5, detect_cycles: true}

      assert {:ok, result} = RelationshipMapper.map_relationships(entity, opts)

      # Should detect the cycle and handle gracefully
      assert result.network_stats.cycles_detected >= 1
      # Should still map the relationship
      assert length(result.relationships) >= 1
      assert result.network_stats.max_depth <= opts[:depth]
    end
  end
end
