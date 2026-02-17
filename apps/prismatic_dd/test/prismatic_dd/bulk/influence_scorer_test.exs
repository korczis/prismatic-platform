defmodule PrismaticDd.Bulk.InfluenceScorerTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Bulk.InfluenceScorer

  # ---------------------------------------------------------------------------
  # Test Helpers -- build the data structures the scorer operates on
  # ---------------------------------------------------------------------------

  defp build_entity_rank(overrides \\ %{}) do
    Map.merge(
      %{
        entity_id: "entity-#{System.unique_integer([:positive])}",
        name: "Test Entity",
        type: :person,
        group: nil,
        influence_score: 0.5,
        community_id: nil,
        connections: 2
      },
      overrides
    )
  end

  defp build_inference_result(overrides \\ %{}) do
    default = %{
      graph: %{
        nodes: %{},
        influence_scores: %{},
        communities: %{},
        anomalies: [],
        inference_metadata: %{density: 0.05}
      },
      investigation_score: 0.75
    }

    deep_merge(default, overrides)
  end

  defp build_scoring_result(overrides \\ %{}) do
    inference = build_inference_result(Map.get(overrides, :inference_result, %{}))

    base = %{
      scored_entities: 10,
      communities_detected: 2,
      anomalies_detected: 0,
      top_entities: [],
      graph_density: 0.05,
      investigation_score: 0.75,
      inference_result: inference
    }

    Map.merge(base, Map.drop(overrides, [:inference_result]))
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn
      _key, left_val, right_val when is_map(left_val) and is_map(right_val) ->
        deep_merge(left_val, right_val)

      _key, _left_val, right_val ->
        right_val
    end)
  end

  # ---------------------------------------------------------------------------
  # generate_influence_report/2 -- report formatting
  # ---------------------------------------------------------------------------

  describe "generate_influence_report/2" do
    @tag :tmp_dir
    test "generates markdown report file and returns path", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "influence-report.md")

      scoring_result = build_scoring_result(%{
        scored_entities: 5,
        communities_detected: 1,
        anomalies_detected: 0,
        top_entities: [
          build_entity_rank(%{
            entity_id: "e-1",
            name: "Jan Novak",
            type: :person,
            group: "forbes",
            influence_score: 0.987654,
            community_id: "c-1",
            connections: 8
          })
        ],
        graph_density: 0.123456,
        investigation_score: 0.8765
      })

      assert {:ok, ^report_path} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      assert File.exists?(report_path)

      content = File.read!(report_path)

      assert content =~ "# DD Bulk Influence Analysis Report"
      assert content =~ "Entities Scored**: 5"
      assert content =~ "Communities Detected**: 1"
      assert content =~ "Anomalies Detected**: 0"
      assert content =~ "Jan Novak"
      assert content =~ "0.987654"
      assert content =~ "forbes"
      assert content =~ "## Top 50 Most Influential Entities"
      assert content =~ "## Graph Metrics"
      assert content =~ "0.123456"
      assert content =~ "0.8765"
      assert content =~ "PrismaticDd.Bulk.InfluenceScorer"
    end

    @tag :tmp_dir
    test "report includes community section when communities exist", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "communities-report.md")

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: %{
              "c-1" => ["alice", "bob", "charlie"],
              "c-2" => ["dave", "eve"]
            },
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.1}
          }
        },
        communities_detected: 2
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "## Community Clusters"
      assert content =~ "c-1"
      assert content =~ "3 members"
      assert content =~ "alice"
      assert content =~ "bob"
      assert content =~ "charlie"
      assert content =~ "c-2"
      assert content =~ "2 members"
    end

    @tag :tmp_dir
    test "report shows 'No communities detected' when empty", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "no-communities.md")

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: %{},
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        },
        communities_detected: 0
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "No communities detected"
    end

    @tag :tmp_dir
    test "report includes anomaly section when anomalies exist", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "anomalies-report.md")

      scoring_result = build_scoring_result(%{
        anomalies_detected: 2,
        inference_result: %{
          graph: %{
            communities: %{},
            anomalies: [
              %{severity: :high, description: "Unusual ownership chain"},
              %{severity: :medium, description: "Circular directorship"}
            ],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        }
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "## Anomalies"
      assert content =~ "[high]"
      assert content =~ "Unusual ownership chain"
      assert content =~ "[medium]"
      assert content =~ "Circular directorship"
    end

    @tag :tmp_dir
    test "report shows 'No anomalies detected' when empty", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "no-anomalies.md")

      scoring_result = build_scoring_result(%{
        anomalies_detected: 0,
        inference_result: %{
          graph: %{
            communities: %{},
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        }
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "No anomalies detected"
    end

    @tag :tmp_dir
    test "report includes cross-group section for connected grouped entities", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "cross-group.md")

      scoring_result = build_scoring_result(%{
        top_entities: [
          build_entity_rank(%{
            name: "Karel Rich",
            group: "forbes",
            type: :person,
            influence_score: 0.95,
            connections: 12
          }),
          build_entity_rank(%{
            name: "Jana MP",
            group: "parliament",
            type: :person,
            influence_score: 0.88,
            connections: 7
          }),
          build_entity_rank(%{
            name: "No Group Entity",
            group: nil,
            influence_score: 0.5,
            connections: 1
          })
        ]
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "## Cross-Group Connections"
      assert content =~ "Group Representation in Top 50"
      assert content =~ "forbes"
      assert content =~ "parliament"
      assert content =~ "Karel Rich"
      assert content =~ "Jana MP"
    end

    @tag :tmp_dir
    test "report shows 'No significant cross-group connections' when none qualify", %{
      tmp_dir: tmp_dir
    } do
      report_path = Path.join(tmp_dir, "no-cross-group.md")

      scoring_result = build_scoring_result(%{
        top_entities: [
          build_entity_rank(%{group: nil, connections: 1}),
          build_entity_rank(%{group: "forbes", connections: 1})
        ]
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "No significant cross-group connections detected"
    end

    @tag :tmp_dir
    test "report creates parent directories if needed", %{tmp_dir: tmp_dir} do
      report_path = Path.join([tmp_dir, "deep", "nested", "dir", "report.md"])

      scoring_result = build_scoring_result()

      assert {:ok, ^report_path} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      assert File.exists?(report_path)
    end
  end

  # ---------------------------------------------------------------------------
  # Report formatting: top entities table
  # ---------------------------------------------------------------------------

  describe "report formatting: top entities table" do
    @tag :tmp_dir
    test "renders ranked table rows with correct ordering", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "ranked.md")

      entities = [
        build_entity_rank(%{name: "First", influence_score: 0.99, type: :person, group: "forbes", community_id: "c-1", connections: 10}),
        build_entity_rank(%{name: "Second", influence_score: 0.50, type: :company, group: nil, community_id: nil, connections: 3}),
        build_entity_rank(%{name: "Third", influence_score: 0.01, type: :unknown, group: "parliament", community_id: "c-2", connections: 0})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "| 1 | First |"
      assert content =~ "| 2 | Second |"
      assert content =~ "| 3 | Third |"
      assert content =~ "| person |"
      assert content =~ "| company |"
      assert content =~ "| unknown |"
    end

    @tag :tmp_dir
    test "handles empty top entities list", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "empty-top.md")

      scoring_result = build_scoring_result(%{top_entities: []})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "## Top 50 Most Influential Entities"
      assert content =~ "| Rank | Entity |"
    end

    @tag :tmp_dir
    test "nil group and community_id render as dash", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "nil-fields.md")

      entities = [
        build_entity_rank(%{name: "NilFields", group: nil, community_id: nil, influence_score: 0.5})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # group and community should be "-" in the table row
      line = content |> String.split("\n") |> Enum.find(&(&1 =~ "NilFields"))
      assert line =~ "| - |"
    end
  end

  # ---------------------------------------------------------------------------
  # Score normalization and float rounding
  # ---------------------------------------------------------------------------

  describe "score normalization and float rounding in reports" do
    @tag :tmp_dir
    test "influence scores are rounded to 6 decimal places in table", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "rounding.md")

      entities = [
        build_entity_rank(%{
          name: "Precise",
          influence_score: 0.123456789012345
        })
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # Should be rounded to 6 decimal places
      assert content =~ "0.123457"
      refute content =~ "0.123456789"
    end

    @tag :tmp_dir
    test "graph density is rounded to 6 decimal places in metrics", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "density-rounding.md")

      scoring_result = build_scoring_result(%{graph_density: 0.123456789})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "0.123457"
    end

    @tag :tmp_dir
    test "investigation score is rounded to 4 decimal places", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "inv-score-rounding.md")

      scoring_result = build_scoring_result(%{investigation_score: 0.876543210})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "0.8765"
    end

    @tag :tmp_dir
    test "zero influence score renders correctly", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "zero-score.md")

      entities = [build_entity_rank(%{name: "ZeroScore", influence_score: 0.0})]
      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "0.0"
    end

    @tag :tmp_dir
    test "integer influence score is converted to float in report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "int-score.md")

      entities = [build_entity_rank(%{name: "IntScore", influence_score: 1})]
      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      # Float.round(1 * 1.0, 6) => 1.0
      assert content =~ "1.0"
    end

    @tag :tmp_dir
    test "very large influence score renders without crash", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "large-score.md")

      entities = [
        build_entity_rank(%{name: "BigScore", influence_score: 999_999.999999})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "BigScore"
      assert content =~ "999999"
    end
  end

  # ---------------------------------------------------------------------------
  # Top-N entity selection logic (via report)
  # ---------------------------------------------------------------------------

  describe "top-N entity selection" do
    @tag :tmp_dir
    test "report renders exactly the entities provided", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "top-n.md")

      entities =
        for i <- 1..5 do
          build_entity_rank(%{
            name: "Entity-#{i}",
            influence_score: 1.0 - i * 0.1
          })
        end

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      for i <- 1..5 do
        assert content =~ "Entity-#{i}"
      end

      # Ranks should be 1-5
      assert content =~ "| 1 |"
      assert content =~ "| 5 |"
      refute content =~ "| 6 |"
    end

    @tag :tmp_dir
    test "single entity renders as rank 1", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "single.md")

      entities = [build_entity_rank(%{name: "OnlyOne", influence_score: 0.42})]
      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "| 1 | OnlyOne |"
    end
  end

  # ---------------------------------------------------------------------------
  # Community detection result processing
  # ---------------------------------------------------------------------------

  describe "community detection result processing" do
    @tag :tmp_dir
    test "communities sorted by member count descending", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "sorted-communities.md")

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: %{
              "small" => ["a"],
              "large" => ["a", "b", "c", "d", "e", "f"],
              "medium" => ["x", "y", "z"]
            },
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        },
        communities_detected: 3
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # large (6) should come before medium (3) which comes before small (1)
      large_pos = :binary.match(content, "6 members") |> elem(0)
      medium_pos = :binary.match(content, "3 members") |> elem(0)
      small_pos = :binary.match(content, "1 members") |> elem(0)

      assert large_pos < medium_pos
      assert medium_pos < small_pos
    end

    @tag :tmp_dir
    test "large communities show preview with (+N more) suffix", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "preview-communities.md")

      members = for i <- 1..10, do: "member-#{i}"

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: %{"big-community" => members},
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        },
        communities_detected: 1
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "10 members"
      # Only first 5 shown, +5 more
      assert content =~ "+5 more"
      assert content =~ "member-1"
      assert content =~ "member-5"
    end

    @tag :tmp_dir
    test "community with exactly 5 members shows no suffix", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "exact-5-community.md")

      members = for i <- 1..5, do: "m-#{i}"

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: %{"just-five" => members},
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        },
        communities_detected: 1
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "5 members"
      refute content =~ "+0 more"
      refute content =~ "(+"
    end

    @tag :tmp_dir
    test "at most 20 communities shown in report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "max-communities.md")

      communities =
        for i <- 1..25, into: %{} do
          {"community-#{String.pad_leading(to_string(i), 2, "0")}", ["member-#{i}"]}
        end

      scoring_result = build_scoring_result(%{
        inference_result: %{
          graph: %{
            communities: communities,
            anomalies: [],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        },
        communities_detected: 25
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # Count community entries (lines starting with "- **")
      community_lines =
        content
        |> String.split("\n")
        |> Enum.filter(&String.starts_with?(&1, "- **community-"))

      assert length(community_lines) == 20
    end
  end

  # ---------------------------------------------------------------------------
  # Entity ranking and sorting
  # ---------------------------------------------------------------------------

  describe "entity ranking and sorting in report" do
    @tag :tmp_dir
    test "entities maintain provided order (pre-sorted by caller)", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "ranking.md")

      entities = [
        build_entity_rank(%{name: "Highest", influence_score: 0.99}),
        build_entity_rank(%{name: "Middle", influence_score: 0.50}),
        build_entity_rank(%{name: "Lowest", influence_score: 0.01})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      highest_pos = :binary.match(content, "Highest") |> elem(0)
      middle_pos = :binary.match(content, "Middle") |> elem(0)
      lowest_pos = :binary.match(content, "Lowest") |> elem(0)

      assert highest_pos < middle_pos
      assert middle_pos < lowest_pos
    end

    @tag :tmp_dir
    test "entities with same score appear in provided order", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "tie-ranking.md")

      entities = [
        build_entity_rank(%{name: "TieA", influence_score: 0.5}),
        build_entity_rank(%{name: "TieB", influence_score: 0.5}),
        build_entity_rank(%{name: "TieC", influence_score: 0.5})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "| 1 | TieA |"
      assert content =~ "| 2 | TieB |"
      assert content =~ "| 3 | TieC |"
    end
  end

  # ---------------------------------------------------------------------------
  # Edge cases: empty, single, zero, very large
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    @tag :tmp_dir
    test "empty entity list produces valid report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "empty.md")

      scoring_result = build_scoring_result(%{
        scored_entities: 0,
        communities_detected: 0,
        anomalies_detected: 0,
        top_entities: [],
        graph_density: 0.0,
        investigation_score: 0.0
      })

      assert {:ok, ^report_path} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "# DD Bulk Influence Analysis Report"
      assert content =~ "Entities Scored**: 0"
      assert content =~ "No communities detected"
      assert content =~ "No anomalies detected"
    end

    @tag :tmp_dir
    test "single entity produces valid report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "single-entity.md")

      scoring_result = build_scoring_result(%{
        scored_entities: 1,
        communities_detected: 0,
        anomalies_detected: 0,
        top_entities: [
          build_entity_rank(%{
            name: "Lonely Entity",
            influence_score: 1.0,
            connections: 0
          })
        ]
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "Lonely Entity"
      assert content =~ "| 1 |"
      refute content =~ "| 2 |"
    end

    @tag :tmp_dir
    test "all entities with zero scores produce valid report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "all-zeros.md")

      entities =
        for i <- 1..3 do
          build_entity_rank(%{
            name: "Zero-#{i}",
            influence_score: 0.0,
            connections: 0
          })
        end

      scoring_result = build_scoring_result(%{
        top_entities: entities,
        graph_density: 0.0,
        investigation_score: 0.0
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      for i <- 1..3 do
        assert content =~ "Zero-#{i}"
      end

      assert content =~ "0.0"
    end

    @tag :tmp_dir
    test "very large score values do not crash report generation", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "large-values.md")

      entities = [
        build_entity_rank(%{
          name: "Mega",
          influence_score: 1_000_000.123456789,
          connections: 999_999
        })
      ]

      scoring_result = build_scoring_result(%{
        top_entities: entities,
        graph_density: 1.0,
        investigation_score: 1_000_000.0
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "Mega"
      assert content =~ "999999"
    end

    @tag :tmp_dir
    test "entity with special characters in name renders safely", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "special-chars.md")

      entities = [
        build_entity_rank(%{
          name: "O'Brien & Sons | Ltd.",
          influence_score: 0.5,
          group: "test-group"
        })
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "O'Brien & Sons | Ltd."
    end

    @tag :tmp_dir
    test "entity with unicode name renders correctly", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "unicode.md")

      entities = [
        build_entity_rank(%{name: "Novotny Prumysl s.r.o.", influence_score: 0.75})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "Novotny Prumysl s.r.o."
    end
  end

  # ---------------------------------------------------------------------------
  # Anomaly section formatting
  # ---------------------------------------------------------------------------

  describe "anomaly section formatting" do
    @tag :tmp_dir
    test "anomalies with missing fields use defaults", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "default-anomalies.md")

      scoring_result = build_scoring_result(%{
        anomalies_detected: 2,
        inference_result: %{
          graph: %{
            communities: %{},
            anomalies: [
              %{},
              %{severity: :critical}
            ],
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        }
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # First anomaly should use defaults
      assert content =~ "[unknown]"
      assert content =~ "Unknown anomaly"
      # Second anomaly has severity but no description
      assert content =~ "[critical]"
    end

    @tag :tmp_dir
    test "at most 20 anomalies shown in report", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "max-anomalies.md")

      anomalies =
        for i <- 1..30 do
          %{severity: :low, description: "Anomaly-#{i}"}
        end

      scoring_result = build_scoring_result(%{
        anomalies_detected: 30,
        inference_result: %{
          graph: %{
            communities: %{},
            anomalies: anomalies,
            nodes: %{},
            influence_scores: %{},
            inference_metadata: %{density: 0.0}
          }
        }
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      anomaly_lines =
        content
        |> String.split("\n")
        |> Enum.filter(&(&1 =~ ~r/^\- \*\*\[/))

      assert length(anomaly_lines) == 20
    end
  end

  # ---------------------------------------------------------------------------
  # Metrics section
  # ---------------------------------------------------------------------------

  describe "metrics section" do
    @tag :tmp_dir
    test "all metric fields present in table", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "metrics.md")

      scoring_result = build_scoring_result(%{
        scored_entities: 42,
        communities_detected: 7,
        anomalies_detected: 3,
        graph_density: 0.054321,
        investigation_score: 0.8765
      })

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      assert content =~ "| Graph Density |"
      assert content =~ "| Investigation Score |"
      assert content =~ "| Entities Scored |"
      assert content =~ "| Communities |"
      assert content =~ "| Anomalies |"
      assert content =~ "| 42 |"
      assert content =~ "| 7 |"
      assert content =~ "| 3 |"
    end
  end

  # ---------------------------------------------------------------------------
  # Cross-group section logic
  # ---------------------------------------------------------------------------

  describe "cross-group section logic" do
    @tag :tmp_dir
    test "entities with nil group are excluded from cross-group analysis", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "nil-group-excluded.md")

      entities = [
        build_entity_rank(%{name: "NoGroup", group: nil, connections: 50}),
        build_entity_rank(%{name: "NoGroupEither", group: nil, connections: 100})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "No significant cross-group connections detected"
    end

    @tag :tmp_dir
    test "entities with group but low connections excluded from notable section", %{
      tmp_dir: tmp_dir
    } do
      report_path = Path.join(tmp_dir, "low-connections.md")

      entities = [
        build_entity_rank(%{name: "LowConn", group: "forbes", connections: 2}),
        build_entity_rank(%{name: "AlsoLow", group: "parliament", connections: 3})
      ]

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      # connections <= 3 means no notable entities (threshold is > 3)
      assert content =~ "No significant cross-group connections detected"
    end

    @tag :tmp_dir
    test "at most 10 notable cross-group entities shown", %{tmp_dir: tmp_dir} do
      report_path = Path.join(tmp_dir, "max-notable.md")

      entities =
        for i <- 1..15 do
          build_entity_rank(%{
            name: "Notable-#{i}",
            group: "group-#{rem(i, 3)}",
            connections: 10 + i,
            influence_score: 1.0 - i * 0.01
          })
        end

      scoring_result = build_scoring_result(%{top_entities: entities})

      assert {:ok, _} =
               InfluenceScorer.generate_influence_report(scoring_result, report_path: report_path)

      content = File.read!(report_path)

      notable_lines =
        content
        |> String.split("\n")
        |> Enum.filter(&(&1 =~ ~r/^- Notable-\d+/))

      assert length(notable_lines) == 10
    end
  end
end
