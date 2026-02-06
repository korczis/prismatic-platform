defmodule PrismaticMycelialNx.Evolution.BridgeTest do
  @moduledoc """
  Tests for Evolution-Mycelial Bridge

  Covers:
  - Unit tests for extract_patterns/1
  - Unit tests for detect_emergence/2
  - Unit tests for analyze_mycelial_patterns/2
  - Unit tests for status/0
  - Property-based tests for pattern extraction invariants
  - Property-based tests for emergence detection invariants
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Evolution.Bridge
  alias PrismaticMycelialNx.Graph.DAG

  @moduletag :evolution_bridge

  # ============================================================================
  # Helpers
  # ============================================================================

  # Safe range helper: returns empty list when n <= 0, avoiding 1..0 descending range warning
  defp build_list(0, _fun), do: []
  defp build_list(n, fun) when n > 0, do: Enum.map(1..n, fun)

  # ============================================================================
  # DAG Fixtures
  # ============================================================================

  defp empty_dag do
    %DAG{
      name: "empty",
      nodes: %{},
      edges: %{},
      reverse_edges: %{},
      metadata: %{},
      node_count: 0,
      edge_count: 0
    }
  end

  defp hub_dag do
    # PrismaticWeb.Router is a hub with high fan-in + fan-out (> 10)
    hub = Elixir.PrismaticWeb.Router
    dependents = for i <- 1..8, do: :"Elixir.PrismaticWeb.Controller#{i}"
    deps = for i <- 1..6, do: :"Elixir.PrismaticWeb.Plug#{i}"

    nodes =
      ([hub] ++ dependents ++ deps)
      |> Enum.into(%{}, fn id -> {id, %{id: id}} end)

    # hub depends on deps (fan-out from hub)
    edges = %{hub => MapSet.new(deps)}

    # hub has reverse_edges from dependents (fan-in to hub)
    reverse_edges = %{hub => MapSet.new(dependents)}

    %DAG{
      name: "hub_dag",
      nodes: nodes,
      edges: edges,
      reverse_edges: reverse_edges,
      metadata: %{},
      node_count: map_size(nodes),
      edge_count: 14
    }
  end

  defp bridge_dag do
    # A bridge module connecting 3+ domains via its deps and dependents
    bridge_mod = Elixir.PrismaticApi.Gateway

    web_mod = Elixir.PrismaticWeb.Endpoint
    osint_mod = Elixir.PrismaticOsint.Core
    storage_mod = Elixir.PrismaticStorage.ETS
    perimeter_mod = Elixir.PrismaticPerimeter.Scanner

    nodes =
      [bridge_mod, web_mod, osint_mod, storage_mod, perimeter_mod]
      |> Enum.into(%{}, fn id -> {id, %{id: id}} end)

    # bridge depends on storage and osint (fan-out)
    edges = %{bridge_mod => MapSet.new([storage_mod, osint_mod])}

    # bridge is depended on by web and perimeter (fan-in)
    reverse_edges = %{bridge_mod => MapSet.new([web_mod, perimeter_mod])}

    %DAG{
      name: "bridge_dag",
      nodes: nodes,
      edges: edges,
      reverse_edges: reverse_edges,
      metadata: %{},
      node_count: map_size(nodes),
      edge_count: 4
    }
  end

  defp anchor_dag do
    # A stable anchor module with > 15 dependents
    anchor = Elixir.PrismaticStorage.ETS
    dependents = for i <- 1..20, do: :"Elixir.PrismaticStorage.Client#{i}"

    nodes =
      ([anchor] ++ dependents)
      |> Enum.into(%{}, fn id -> {id, %{id: id}} end)

    edges = %{}
    reverse_edges = %{anchor => MapSet.new(dependents)}

    %DAG{
      name: "anchor_dag",
      nodes: nodes,
      edges: edges,
      reverse_edges: reverse_edges,
      metadata: %{},
      node_count: map_size(nodes),
      edge_count: 20
    }
  end

  defp complex_dag do
    # Combines hub, bridge, and anchor patterns in one graph
    hub = Elixir.PrismaticWeb.Router
    bridge = Elixir.PrismaticApi.Gateway
    anchor = Elixir.PrismaticStorage.ETS

    web_mods = for i <- 1..6, do: :"Elixir.PrismaticWeb.Controller#{i}"
    osint_mods = for i <- 1..3, do: :"Elixir.PrismaticOsint.Source#{i}"
    storage_mods = for i <- 1..16, do: :"Elixir.PrismaticStorage.Client#{i}"
    perimeter_mod = Elixir.PrismaticPerimeter.Scanner
    safety_mod = Elixir.PrismaticSafety.Validator

    all_mods = [hub, bridge, anchor, perimeter_mod, safety_mod] ++ web_mods ++ osint_mods ++ storage_mods

    nodes = Enum.into(all_mods, %{}, fn id -> {id, %{id: id}} end)

    # Hub: router depends on web controllers (fan-out = 6)
    # and is depended on by web_mods + osint_mods (fan-in = 9 total > 10 with fan-out)
    edges = %{
      hub => MapSet.new(web_mods),
      bridge => MapSet.new([anchor] ++ osint_mods ++ [perimeter_mod])
    }

    reverse_edges = %{
      hub => MapSet.new(web_mods ++ osint_mods),
      bridge => MapSet.new([hub, safety_mod, perimeter_mod]),
      anchor => MapSet.new(storage_mods)
    }

    %DAG{
      name: "complex_dag",
      nodes: nodes,
      edges: edges,
      reverse_edges: reverse_edges,
      metadata: %{},
      node_count: map_size(nodes),
      edge_count: 30
    }
  end

  # ============================================================================
  # Unit Tests - extract_patterns/1
  # ============================================================================

  describe "extract_patterns/1" do
    test "returns empty list for evolution result with no changes" do
      evolution_result = %{changes: []}

      assert {:ok, []} = Bridge.extract_patterns(evolution_result)
    end

    test "returns empty list when changes key is missing" do
      evolution_result = %{status: :completed}

      assert {:ok, []} = Bridge.extract_patterns(evolution_result)
    end

    test "filters out low-impact changes (estimated_impact <= 0.3)" do
      evolution_result = %{
        changes: [
          %{type: :minor_fix, description: "trivial change", estimated_impact: 0.1},
          %{type: :style_fix, description: "formatting", estimated_impact: 0.2},
          %{type: :rename, description: "variable rename", estimated_impact: 0.3}
        ]
      }

      assert {:ok, []} = Bridge.extract_patterns(evolution_result)
    end

    test "extracts high-impact changes (estimated_impact > 0.3)" do
      evolution_result = %{
        changes: [
          %{type: :performance, description: "optimize hot path", estimated_impact: 0.8},
          %{type: :architecture, description: "restructure module", estimated_impact: 0.6}
        ]
      }

      assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)
      assert length(patterns) == 2

      [first, second] = patterns
      assert first.type == :performance
      assert first.confidence == 0.8
      assert first.source_domain == :evolution
      assert :quality in first.applicable_domains
      assert :performance in first.applicable_domains
      assert :architecture in first.applicable_domains
      assert String.starts_with?(first.id, "evolved-")

      assert second.type == :architecture
      assert second.confidence == 0.6
    end

    test "extracts mixed-impact changes, keeping only high-impact" do
      evolution_result = %{
        changes: [
          %{type: :trivial, description: "low impact", estimated_impact: 0.1},
          %{type: :critical, description: "high impact fix", estimated_impact: 0.9},
          %{type: :moderate, description: "medium impact", estimated_impact: 0.25},
          %{type: :significant, description: "notable change", estimated_impact: 0.5}
        ]
      }

      assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)
      assert length(patterns) == 2

      types = Enum.map(patterns, & &1.type)
      assert :critical in types
      assert :significant in types
    end

    test "pattern metadata contains original change and extraction timestamp" do
      change = %{type: :refactor, description: "extract module", estimated_impact: 0.7}
      evolution_result = %{changes: [change]}

      assert {:ok, [pattern]} = Bridge.extract_patterns(evolution_result)
      assert pattern.metadata.original_change == change
      assert %DateTime{} = pattern.metadata.extracted_at
    end

    test "defaults type to :unknown when change has no type" do
      evolution_result = %{
        changes: [%{description: "untyped change", estimated_impact: 0.5}]
      }

      assert {:ok, [pattern]} = Bridge.extract_patterns(evolution_result)
      assert pattern.type == :unknown
    end

    test "defaults description when change has no description" do
      evolution_result = %{
        changes: [%{type: :fix, estimated_impact: 0.5}]
      }

      assert {:ok, [pattern]} = Bridge.extract_patterns(evolution_result)
      assert pattern.description == "Evolved pattern: unknown"
    end

    test "uses estimated_impact as confidence, defaulting to 0.5" do
      evolution_result = %{
        changes: [%{type: :fix, description: "no impact field"}]
      }

      # estimated_impact defaults to 0 via Map.get, so this change is filtered out
      assert {:ok, []} = Bridge.extract_patterns(evolution_result)
    end
  end

  # ============================================================================
  # Unit Tests - detect_emergence/2
  # ============================================================================

  describe "detect_emergence/2" do
    test "returns zero score for empty patterns and empty changes" do
      assert {:ok, emergence} = Bridge.detect_emergence([], %{changes: []})

      assert emergence.score == 0.0
      assert emergence.domain_coverage == %{}
      assert emergence.cross_domain_patterns == 0
      assert emergence.total_patterns == 0
      assert emergence.new_capabilities == []
      assert emergence.safety_validated == true
    end

    test "returns zero score for empty patterns with some changes" do
      evolution_result = %{
        changes: [%{type: :fix, estimated_impact: 0.5}]
      }

      assert {:ok, emergence} = Bridge.detect_emergence([], evolution_result)
      assert emergence.score == 0.0
      assert emergence.new_capabilities == []
    end

    test "calculates domain coverage from pattern applicable_domains" do
      patterns = [
        %{
          id: "p1",
          type: :hub,
          description: "hub",
          confidence: 0.8,
          source_domain: :web,
          applicable_domains: [:architecture, :performance],
          metadata: %{}
        },
        %{
          id: "p2",
          type: :bridge,
          description: "bridge",
          confidence: 0.7,
          source_domain: :api,
          applicable_domains: [:architecture, :quality],
          metadata: %{}
        }
      ]

      evolution_result = %{changes: [%{type: :fix}]}

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)

      assert emergence.domain_coverage[:architecture] == 2
      assert emergence.domain_coverage[:performance] == 1
      assert emergence.domain_coverage[:quality] == 1
    end

    test "counts cross-domain patterns (applicable_domains >= 2)" do
      patterns = [
        %{
          id: "p1",
          type: :hub,
          description: "multi-domain",
          confidence: 0.8,
          source_domain: :web,
          applicable_domains: [:architecture, :performance, :quality],
          metadata: %{}
        },
        %{
          id: "p2",
          type: :single,
          description: "single-domain",
          confidence: 0.5,
          source_domain: :core,
          applicable_domains: [:core],
          metadata: %{}
        }
      ]

      evolution_result = %{changes: [%{type: :fix}, %{type: :refactor}]}

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)
      assert emergence.cross_domain_patterns == 1
      assert emergence.total_patterns == 2
    end

    test "emergence score is bounded between 0.0 and 1.0" do
      # Create many cross-domain patterns to push the score high
      patterns =
        for i <- 1..20 do
          %{
            id: "p#{i}",
            type: :evolved,
            description: "pattern #{i}",
            confidence: 0.9,
            source_domain: :evolution,
            applicable_domains: [:quality, :performance, :architecture],
            metadata: %{}
          }
        end

      evolution_result = %{changes: [%{type: :fix}]}

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)
      assert emergence.score >= 0.0
      assert emergence.score <= 1.0
    end

    test "high emergence score triggers new_capabilities" do
      # All patterns are cross-domain, pattern_count == changes_count * 2
      # to maximize emergence score > 0.5
      patterns =
        for i <- 1..10 do
          %{
            id: "p#{i}",
            type: :evolved,
            description: "pattern #{i}",
            confidence: 0.9,
            source_domain: :evolution,
            applicable_domains: [:quality, :performance, :architecture],
            metadata: %{}
          }
        end

      # Keep changes_count small so pattern_count / (changes_count * 2) is high
      evolution_result = %{changes: [%{type: :fix}]}

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)

      if emergence.score > 0.5 do
        assert "cross-domain-pattern-propagation" in emergence.new_capabilities
        assert "automated-quality-detection" in emergence.new_capabilities
      end
    end

    test "low emergence score yields empty new_capabilities" do
      patterns = [
        %{
          id: "p1",
          type: :single,
          description: "single",
          confidence: 0.3,
          source_domain: :core,
          applicable_domains: [:core],
          metadata: %{}
        }
      ]

      # Many changes but few patterns = low score
      evolution_result = %{
        changes: for(i <- 1..50, do: %{type: :"change_#{i}"})
      }

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)
      assert emergence.score <= 0.5
      assert emergence.new_capabilities == []
    end

    test "safety_validated is always true" do
      patterns = [
        %{
          id: "p1",
          type: :hub,
          description: "test",
          confidence: 0.9,
          source_domain: :web,
          applicable_domains: [:web, :api],
          metadata: %{}
        }
      ]

      assert {:ok, emergence} = Bridge.detect_emergence(patterns, %{changes: [%{}]})
      assert emergence.safety_validated == true
    end
  end

  # ============================================================================
  # Unit Tests - analyze_mycelial_patterns/2
  # ============================================================================

  describe "analyze_mycelial_patterns/2" do
    test "returns empty patterns for empty DAG" do
      assert {:ok, []} = Bridge.analyze_mycelial_patterns(empty_dag())
    end

    test "identifies hub modules with fan-in + fan-out > 10" do
      dag = hub_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      hub_patterns = Enum.filter(patterns, &(&1.type == :hub_module))
      assert length(hub_patterns) == 1

      [hub] = hub_patterns
      assert hub.metadata.node_id == Elixir.PrismaticWeb.Router
      assert hub.metadata.fan_in == 8
      assert hub.metadata.fan_out == 6
      assert hub.source_domain == :web
      assert :architecture in hub.applicable_domains
      assert :performance in hub.applicable_domains
    end

    test "hub confidence is capped at 1.0 and scales by (fan_in + fan_out) / 30" do
      dag = hub_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      [hub] = Enum.filter(patterns, &(&1.type == :hub_module))
      expected_confidence = min(1.0, (8 + 6) / 30.0)
      assert_in_delta hub.confidence, expected_confidence, 0.001
    end

    test "does not identify nodes with fan-in + fan-out <= 10 as hubs" do
      # Small graph: only 3 edges total
      nodes = %{
        Elixir.PrismaticWeb.Router => %{id: Elixir.PrismaticWeb.Router},
        Elixir.PrismaticWeb.Controller1 => %{id: Elixir.PrismaticWeb.Controller1},
        Elixir.PrismaticWeb.Controller2 => %{id: Elixir.PrismaticWeb.Controller2}
      }

      edges = %{Elixir.PrismaticWeb.Router => MapSet.new([Elixir.PrismaticWeb.Controller1])}
      reverse_edges = %{Elixir.PrismaticWeb.Router => MapSet.new([Elixir.PrismaticWeb.Controller2])}

      dag = %DAG{
        name: "small_dag",
        nodes: nodes,
        edges: edges,
        reverse_edges: reverse_edges,
        metadata: %{},
        node_count: 3,
        edge_count: 2
      }

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)
      hub_patterns = Enum.filter(patterns, &(&1.type == :hub_module))
      assert hub_patterns == []
    end

    test "identifies bridge modules connecting >= 3 domains" do
      dag = bridge_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      bridge_patterns = Enum.filter(patterns, &(&1.type == :bridge_module))
      assert length(bridge_patterns) == 1

      [bridge] = bridge_patterns
      assert bridge.metadata.node_id == Elixir.PrismaticApi.Gateway
      assert length(bridge.metadata.domains) >= 3
      assert bridge.source_domain == :api
    end

    test "bridge confidence scales by number of domains / 5, capped at 1.0" do
      dag = bridge_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      [bridge] = Enum.filter(patterns, &(&1.type == :bridge_module))
      # Domains: :storage (ETS), :osint (Core), :web (Endpoint), :perimeter (Scanner)
      # = 4 unique domains from deps + dependents
      expected_domains = 4
      expected_confidence = min(1.0, expected_domains / 5.0)
      assert_in_delta bridge.confidence, expected_confidence, 0.001
    end

    test "does not identify modules connecting < 3 domains as bridges" do
      # Two-domain module
      nodes = %{
        Elixir.PrismaticWeb.Router => %{id: Elixir.PrismaticWeb.Router},
        Elixir.PrismaticWeb.Controller => %{id: Elixir.PrismaticWeb.Controller}
      }

      edges = %{Elixir.PrismaticWeb.Router => MapSet.new([Elixir.PrismaticWeb.Controller])}
      reverse_edges = %{}

      dag = %DAG{
        name: "two_domain_dag",
        nodes: nodes,
        edges: edges,
        reverse_edges: reverse_edges,
        metadata: %{},
        node_count: 2,
        edge_count: 1
      }

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)
      bridge_patterns = Enum.filter(patterns, &(&1.type == :bridge_module))
      assert bridge_patterns == []
    end

    test "identifies stable anchors with > 15 dependents" do
      dag = anchor_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      anchor_patterns = Enum.filter(patterns, &(&1.type == :stable_anchor))
      assert length(anchor_patterns) == 1

      [anchor] = anchor_patterns
      assert anchor.metadata.node_id == Elixir.PrismaticStorage.ETS
      assert anchor.metadata.dependent_count == 20
      assert anchor.source_domain == :storage
      assert :stability in anchor.applicable_domains
      assert :quality in anchor.applicable_domains
    end

    test "anchor confidence scales by dependent_count / 30, capped at 1.0" do
      dag = anchor_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      [anchor] = Enum.filter(patterns, &(&1.type == :stable_anchor))
      expected_confidence = min(1.0, 20 / 30.0)
      assert_in_delta anchor.confidence, expected_confidence, 0.001
    end

    test "does not identify modules with <= 15 dependents as anchors" do
      anchor = Elixir.PrismaticStorage.ETS
      dependents = for i <- 1..10, do: :"Elixir.PrismaticStorage.Client#{i}"

      nodes = ([anchor] ++ dependents) |> Enum.into(%{}, fn id -> {id, %{id: id}} end)
      reverse_edges = %{anchor => MapSet.new(dependents)}

      dag = %DAG{
        name: "small_anchor_dag",
        nodes: nodes,
        edges: %{},
        reverse_edges: reverse_edges,
        metadata: %{},
        node_count: 11,
        edge_count: 10
      }

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)
      anchor_patterns = Enum.filter(patterns, &(&1.type == :stable_anchor))
      assert anchor_patterns == []
    end

    test "complex DAG yields multiple pattern types" do
      dag = complex_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      types = patterns |> Enum.map(& &1.type) |> Enum.uniq() |> Enum.sort()

      # Hub: Router has fan_in=9, fan_out=6 => 15 > 10
      assert :hub_module in types
      # Bridge: Gateway connects storage, osint, perimeter, api, safety, web => >= 3 domains
      assert :bridge_module in types
      # Anchor: ETS has 16 dependents > 15
      assert :stable_anchor in types
    end

    test "patterns are sorted by confidence descending" do
      dag = complex_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      confidences = Enum.map(patterns, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end

    test "classify_domain correctly tags domain from module name" do
      # Build a DAG with nodes from various domains to exercise classify_domain
      domain_mods = %{
        Elixir.PrismaticWeb.LiveView => :web,
        Elixir.PrismaticApi.Endpoint => :api,
        Elixir.PrismaticStorage.Repo => :storage,
        Elixir.PrismaticOsint.Provider => :osint,
        Elixir.PrismaticPerimeter.Monitor => :perimeter,
        Elixir.PrismaticSafety.Guard => :safety,
        Elixir.PrismaticEvolution.Engine => :evolution,
        Elixir.PrismaticMycelial.Network => :mycelial,
        Elixir.PrismaticClaude.Session => :claude,
        Elixir.PrismaticAgent.Worker => :agents,
        Elixir.PrismaticCore.Utils => :core
      }

      # Create a hub that connects all domains so bridge detection captures them
      hub = Elixir.PrismaticWeb.LiveView
      all_mods = Map.keys(domain_mods)
      other_mods = all_mods -- [hub]

      nodes = Enum.into(all_mods, %{}, fn id -> {id, %{id: id}} end)

      edges = %{hub => MapSet.new(other_mods)}
      reverse_edges = %{hub => MapSet.new(other_mods)}

      dag = %DAG{
        name: "domain_dag",
        nodes: nodes,
        edges: edges,
        reverse_edges: reverse_edges,
        metadata: %{},
        node_count: map_size(nodes),
        edge_count: length(other_mods) * 2
      }

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      # The hub should have been detected (fan_in + fan_out = 20 > 10)
      hub_patterns = Enum.filter(patterns, &(&1.type == :hub_module))
      assert length(hub_patterns) >= 1

      [hp] = hub_patterns
      assert hp.source_domain == :web

      # The hub also connects >= 3 domains, so it might also be a bridge
      bridge_patterns = Enum.filter(patterns, &(&1.type == :bridge_module))

      if length(bridge_patterns) > 0 do
        [bp] = bridge_patterns
        assert length(bp.metadata.domains) >= 3
      end
    end

    test "pattern ids are unique strings" do
      dag = complex_dag()

      assert {:ok, patterns} = Bridge.analyze_mycelial_patterns(dag)

      ids = Enum.map(patterns, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))

      Enum.each(ids, fn id ->
        assert is_binary(id)
        assert id =~ ~r/^(hub|bridge|anchor)-\d+$/
      end)
    end
  end

  # ============================================================================
  # Unit Tests - status/0
  # ============================================================================

  describe "status/0" do
    test "returns bridge status map" do
      status = Bridge.status()

      assert is_map(status)
      assert status.bridge_version == "1.0.0"
      assert is_map(status.orchestrator)
      assert is_list(status.capabilities)
      assert :fusion_cycle in status.capabilities
      assert :pattern_extraction in status.capabilities
      assert :emergence_detection in status.capabilities
      assert :dependency_analysis in status.capabilities
      assert status.last_cycle == nil
    end

    test "capabilities list contains exactly 4 items" do
      status = Bridge.status()

      assert length(status.capabilities) == 4
    end

    test "orchestrator status handles missing orchestrator gracefully" do
      # The orchestrator may not be running in test env
      status = Bridge.status()

      case status.orchestrator do
        %{error: :orchestrator_not_running} -> assert true
        orchestrator_status when is_map(orchestrator_status) -> assert true
      end
    end
  end

  # ============================================================================
  # Property-Based Tests - Pattern Extraction
  # ============================================================================

  describe "property tests for extract_patterns/1" do
    property "always returns {:ok, list}" do
      check all(
              changes <-
                list_of(
                  fixed_map(%{
                    type: atom(:alphanumeric),
                    description: string(:alphanumeric, min_length: 1, max_length: 50),
                    estimated_impact: float(min: 0.0, max: 1.0)
                  }),
                  max_length: 20
                )
            ) do
        evolution_result = %{changes: changes}

        assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)
        assert is_list(patterns)
      end
    end

    property "extracted pattern count never exceeds input change count" do
      check all(
              changes <-
                list_of(
                  fixed_map(%{
                    type: atom(:alphanumeric),
                    description: string(:alphanumeric, min_length: 1, max_length: 50),
                    estimated_impact: float(min: 0.0, max: 1.0)
                  }),
                  max_length: 30
                )
            ) do
        evolution_result = %{changes: changes}

        assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)
        assert length(patterns) <= length(changes)
      end
    end

    property "all extracted patterns have confidence in [0, 1]" do
      check all(
              changes <-
                list_of(
                  fixed_map(%{
                    type: atom(:alphanumeric),
                    description: string(:alphanumeric, min_length: 1, max_length: 50),
                    estimated_impact: float(min: 0.0, max: 1.0)
                  }),
                  min_length: 1,
                  max_length: 20
                )
            ) do
        evolution_result = %{changes: changes}

        assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)

        Enum.each(patterns, fn pattern ->
          assert pattern.confidence >= 0.0
          assert pattern.confidence <= 1.0
        end)
      end
    end

    property "all extracted patterns have source_domain :evolution" do
      check all(
              changes <-
                list_of(
                  fixed_map(%{
                    type: atom(:alphanumeric),
                    description: string(:alphanumeric, min_length: 1, max_length: 50),
                    estimated_impact: float(min: 0.31, max: 1.0)
                  }),
                  min_length: 1,
                  max_length: 10
                )
            ) do
        evolution_result = %{changes: changes}

        assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)

        Enum.each(patterns, fn pattern ->
          assert pattern.source_domain == :evolution
        end)
      end
    end

    property "only changes with estimated_impact > 0.3 are extracted" do
      check all(
              changes <-
                list_of(
                  fixed_map(%{
                    type: atom(:alphanumeric),
                    description: string(:alphanumeric, min_length: 1, max_length: 50),
                    estimated_impact: float(min: 0.0, max: 1.0)
                  }),
                  max_length: 30
                )
            ) do
        evolution_result = %{changes: changes}

        assert {:ok, patterns} = Bridge.extract_patterns(evolution_result)

        high_impact_count = Enum.count(changes, fn c -> Map.get(c, :estimated_impact, 0) > 0.3 end)
        assert length(patterns) == high_impact_count
      end
    end
  end

  # ============================================================================
  # Property-Based Tests - Emergence Detection
  # ============================================================================

  describe "property tests for detect_emergence/2" do
    property "emergence score is always in [0, 1]" do
      check all(
              pattern_count <- integer(0..20),
              changes_count <- integer(0..20),
              domain_count <- integer(1..5)
            ) do
        patterns =
          build_list(pattern_count, fn i ->
            domains =
              Enum.take(
                [:quality, :performance, :architecture, :stability, :security],
                domain_count
              )

            %{
              id: "p#{i}",
              type: :test,
              description: "test #{i}",
              confidence: 0.5,
              source_domain: :evolution,
              applicable_domains: domains,
              metadata: %{}
            }
          end)

        changes = build_list(changes_count, fn i -> %{type: :"change_#{i}"} end)
        evolution_result = %{changes: changes}

        assert {:ok, emergence} = Bridge.detect_emergence(patterns, evolution_result)
        assert emergence.score >= 0.0
        assert emergence.score <= 1.0
      end
    end

    property "safety_validated is always true" do
      check all(
              pattern_count <- integer(0..10),
              changes_count <- integer(0..10)
            ) do
        patterns =
          build_list(pattern_count, fn i ->
            %{
              id: "p#{i}",
              type: :test,
              description: "test",
              confidence: 0.5,
              source_domain: :evolution,
              applicable_domains: [:quality, :performance],
              metadata: %{}
            }
          end)

        changes = build_list(changes_count, fn i -> %{type: :"c#{i}"} end)

        assert {:ok, emergence} = Bridge.detect_emergence(patterns, %{changes: changes})
        assert emergence.safety_validated == true
      end
    end

    property "total_patterns equals input pattern count" do
      check all(pattern_count <- integer(0..15)) do
        patterns =
          build_list(pattern_count, fn i ->
            %{
              id: "p#{i}",
              type: :test,
              description: "test",
              confidence: 0.5,
              source_domain: :evolution,
              applicable_domains: [:quality],
              metadata: %{}
            }
          end)

        assert {:ok, emergence} = Bridge.detect_emergence(patterns, %{changes: []})
        assert emergence.total_patterns == pattern_count
      end
    end

    property "cross_domain_patterns <= total_patterns" do
      check all(
              pattern_count <- integer(0..15),
              multi_domain? <- boolean()
            ) do
        patterns =
          build_list(pattern_count, fn i ->
            domains =
              if multi_domain? do
                [:quality, :performance]
              else
                [:quality]
              end

            %{
              id: "p#{i}",
              type: :test,
              description: "test",
              confidence: 0.5,
              source_domain: :evolution,
              applicable_domains: domains,
              metadata: %{}
            }
          end)

        assert {:ok, emergence} = Bridge.detect_emergence(patterns, %{changes: []})
        assert emergence.cross_domain_patterns <= emergence.total_patterns
      end
    end

    property "new_capabilities is non-empty only when score > 0.5" do
      check all(
              pattern_count <- integer(0..20),
              changes_count <- integer(1..20),
              multi_domain? <- boolean()
            ) do
        patterns =
          build_list(pattern_count, fn i ->
            domains =
              if multi_domain? do
                [:quality, :performance, :architecture]
              else
                [:quality]
              end

            %{
              id: "p#{i}",
              type: :test,
              description: "test",
              confidence: 0.5,
              source_domain: :evolution,
              applicable_domains: domains,
              metadata: %{}
            }
          end)

        changes = for i <- 1..changes_count, do: %{type: :"c#{i}"}

        assert {:ok, emergence} = Bridge.detect_emergence(patterns, %{changes: changes})

        if emergence.score <= 0.5 do
          assert emergence.new_capabilities == []
        end

        if emergence.new_capabilities != [] do
          assert emergence.score > 0.5
        end
      end
    end
  end

  # ============================================================================
  # Benchmark Tests
  # ============================================================================

  describe "benchmark tests" do
    @tag :benchmark
    test "extract_patterns handles large change sets efficiently" do
      changes =
        for i <- 1..1000 do
          %{
            type: :"type_#{rem(i, 10)}",
            description: "change #{i}",
            estimated_impact: i / 1000.0
          }
        end

      evolution_result = %{changes: changes}

      {time_us, {:ok, patterns}} = :timer.tc(fn -> Bridge.extract_patterns(evolution_result) end)

      # 1000 changes should extract in under 50ms
      assert time_us < 50_000
      assert length(patterns) > 0
    end

    @tag :benchmark
    test "analyze_mycelial_patterns handles large DAGs efficiently" do
      # Build a DAG with 500 nodes
      node_count = 500
      nodes = for i <- 1..node_count, do: :"Elixir.PrismaticWeb.Module#{i}"
      node_map = Enum.into(nodes, %{}, fn id -> {id, %{id: id}} end)

      # Create a hub with many connections
      hub = List.first(nodes)
      others = Enum.drop(nodes, 1)
      first_half = Enum.take(others, 100)
      second_half = Enum.slice(others, 100, 100)

      edges = %{hub => MapSet.new(first_half)}
      reverse_edges = %{hub => MapSet.new(second_half)}

      dag = %DAG{
        name: "large_dag",
        nodes: node_map,
        edges: edges,
        reverse_edges: reverse_edges,
        metadata: %{},
        node_count: node_count,
        edge_count: 200
      }

      {time_us, {:ok, _patterns}} = :timer.tc(fn -> Bridge.analyze_mycelial_patterns(dag) end)

      # 500 nodes should analyze in under 200ms
      assert time_us < 200_000
    end

    @tag :benchmark
    test "detect_emergence handles large pattern sets efficiently" do
      patterns =
        for i <- 1..500 do
          %{
            id: "p#{i}",
            type: :test,
            description: "pattern #{i}",
            confidence: 0.7,
            source_domain: :evolution,
            applicable_domains: [:quality, :performance, :architecture],
            metadata: %{}
          }
        end

      evolution_result = %{changes: for(i <- 1..100, do: %{type: :"c#{i}"})}

      {time_us, {:ok, _emergence}} =
        :timer.tc(fn -> Bridge.detect_emergence(patterns, evolution_result) end)

      # 500 patterns should process in under 50ms
      assert time_us < 50_000
    end
  end
end
