defmodule PrismaticOverride.GuiltTracerTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.GuiltTracer

  setup do
    ensure_ethics_tables()
    :ok
  end

  defp ensure_ethics_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "trace/2" do
    test "returns complete trace result structure" do
      structure = %{
        actors: ["person_a"],
        actions: ["decision"],
        justifications: ["standard reason"],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert Map.has_key?(result, :displacement_detected)
      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :responsibility_map)
      assert Map.has_key?(result, :original_source)
      assert Map.has_key?(result, :displacement_chain)
      assert Map.has_key?(result, :accountability_gaps)
      assert Map.has_key?(result, :exposure_recommendations)
      assert result.trace_mode == :exposure_only
    end

    test "detects blame attribution displacement" do
      structure = %{
        actors: ["manager"],
        actions: ["cut budget"],
        justifications: ["It was their fault, they caused this situation"],
        blame_statements: ["Blame lies with the vendor"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :blame_attribution in pattern_types
    end

    test "detects victim blaming displacement" do
      structure = %{
        actors: ["authority"],
        justifications: [
          "They asked for it by not complying",
          "Brought it on themselves with their choices"
        ],
        blame_statements: ["Should have known the consequences"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :victim_blaming in pattern_types
    end

    test "detects circumstantial deflection" do
      structure = %{
        actors: ["team"],
        justifications: ["Circumstances forced our hand, the situation required this approach"],
        blame_statements: ["The environment demanded this action"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :circumstantial_deflection in pattern_types
    end

    test "detects authority delegation displacement" do
      structure = %{
        actors: ["employee"],
        justifications: ["Orders from above, management decided this policy mandated action"],
        blame_statements: ["Leadership required this"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :authority_delegation in pattern_types
    end

    test "detects collective diffusion" do
      structure = %{
        actors: ["group"],
        justifications: ["Everyone agreed, team decision made by group consensus"],
        blame_statements: ["Nobody objected at the time"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :collective_diffusion in pattern_types
    end

    test "detects temporal displacement" do
      structure = %{
        actors: ["current_team"],
        justifications: ["Past decisions created this, inherited problem from legacy issue"],
        blame_statements: ["Before my time on the team"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :temporal_displacement in pattern_types
    end

    test "detects structural excuse" do
      structure = %{
        actors: ["individual"],
        justifications: ["System requires this approach, the process demands compliance"],
        blame_statements: ["Institution mandates this behavior"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :structural_excuse in pattern_types
    end

    test "detects role-based deflection" do
      structure = %{
        actors: ["worker"],
        justifications: ["Just my job to follow through, my role requires this action"],
        blame_statements: ["Professional duty demanded compliance"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == true

      pattern_types = Enum.map(result.patterns, & &1.type)
      assert :role_based_deflection in pattern_types
    end

    test "returns no displacement for clean structure" do
      structure = %{
        actors: ["responsible_person"],
        actions: ["took corrective action"],
        justifications: ["We identified the issue and addressed it directly"],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert result.displacement_detected == false
      assert result.patterns == []
    end

    test "builds responsibility map correctly" do
      structure = %{
        actors: ["actor1", "actor2"],
        justifications: ["It was their fault, they caused the problem"],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      map = result.responsibility_map

      assert is_list(map.claimed)
      assert is_list(map.actual)
      assert is_list(map.displaced_to)
      assert is_float(map.accountability_score)
      assert map.accountability_score >= 0.0
      assert map.accountability_score <= 1.0
    end

    test "accountability score decreases with more displacement" do
      no_displacement = %{
        actors: ["responsible"],
        justifications: ["We own this decision"],
        blame_statements: []
      }

      heavy_displacement = %{
        actors: ["deflector"],
        justifications: [
          "It was their fault, they caused it",
          "Everyone agreed, team decision",
          "Orders from above, management decided"
        ],
        blame_statements: [
          "Blame lies with others",
          "They brought it on themselves"
        ]
      }

      assert {:ok, clean_result} = GuiltTracer.trace(no_displacement)
      assert {:ok, heavy_result} = GuiltTracer.trace(heavy_displacement)

      assert clean_result.responsibility_map.accountability_score >
               heavy_result.responsibility_map.accountability_score
    end

    test "traces displacement chain from primary actor" do
      structure = %{
        actors: ["primary_actor", "secondary"],
        justifications: ["It was their fault, orders from above"],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      chain = result.displacement_chain

      if length(chain) > 0 do
        Enum.each(chain, fn link ->
          assert Map.has_key?(link, :from)
          assert Map.has_key?(link, :to)
          assert Map.has_key?(link, :mechanism)
          assert Map.has_key?(link, :strength)
          assert link.from == "primary_actor"
        end)
      end
    end

    test "identifies original source from displacement chain" do
      structure = %{
        actors: ["originator"],
        justifications: ["It was their fault, they caused this"],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)

      if result.displacement_detected do
        assert result.original_source != nil
        assert result.original_source.entity == "originator"
        assert is_list(result.original_source.displaced_via)
      end
    end

    test "identifies accountability gaps" do
      structure = %{
        actors: ["team"],
        justifications: [
          "Everyone agreed, team decision, we all participated",
          "Orders from above, management decided",
          "System requires this, process demands it",
          "Past decisions, legacy issue, before my time"
        ],
        blame_statements: []
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert length(result.accountability_gaps) > 0
    end

    test "generates exposure recommendations" do
      structure = %{
        actors: ["actor"],
        justifications: ["They asked for it, brought it on themselves"],
        blame_statements: ["Their own fault"]
      }

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert length(result.exposure_recommendations) > 0

      # Should include base recommendations
      assert Enum.any?(result.exposure_recommendations, &String.contains?(&1, "responsibility"))
    end

    test "handles structure with default empty lists" do
      structure = %{}

      assert {:ok, result} = GuiltTracer.trace(structure)
      assert is_boolean(result.displacement_detected)
    end

    test "returns error for non-map structure" do
      assert {:error, :invalid_structure} = GuiltTracer.trace("not a map")
    end

    test "returns error for list input" do
      assert {:error, :invalid_structure} = GuiltTracer.trace([1, 2, 3])
    end
  end

  describe "list_patterns/0" do
    test "returns all 8 displacement patterns" do
      patterns = GuiltTracer.list_patterns()
      assert is_map(patterns)
      assert map_size(patterns) == 8

      expected = [
        :blame_attribution,
        :victim_blaming,
        :circumstantial_deflection,
        :authority_delegation,
        :collective_diffusion,
        :temporal_displacement,
        :structural_excuse,
        :role_based_deflection
      ]

      Enum.each(expected, fn key ->
        assert Map.has_key?(patterns, key), "Missing pattern: #{key}"
      end)
    end

    test "each pattern has required fields" do
      patterns = GuiltTracer.list_patterns()

      Enum.each(patterns, fn {_name, config} ->
        assert Map.has_key?(config, :markers)
        assert Map.has_key?(config, :target_type)
        assert Map.has_key?(config, :severity)
        assert is_list(config.markers)
        assert length(config.markers) > 0
        assert is_atom(config.target_type)
      end)
    end

    test "victim_blaming has highest severity" do
      patterns = GuiltTracer.list_patterns()
      assert patterns.victim_blaming.severity == 0.9
    end
  end

  describe "calculate_accountability_score/1" do
    test "returns high score for no displacement" do
      structure = %{
        actors: ["responsible"],
        justifications: ["We made this decision and own it"],
        blame_statements: []
      }

      score = GuiltTracer.calculate_accountability_score(structure)
      assert is_float(score)
      assert score >= 0.7
    end

    test "returns low score for heavy displacement" do
      structure = %{
        actors: ["deflector"],
        justifications: [
          "It was their fault, they caused everything",
          "Everyone agreed, nobody objected",
          "Management decided, orders from above"
        ],
        blame_statements: ["Blame lies with them", "They brought it on themselves"]
      }

      score = GuiltTracer.calculate_accountability_score(structure)
      assert is_float(score)
      assert score <= 0.5
    end

    test "returns 0.0 for invalid structure" do
      score = GuiltTracer.calculate_accountability_score("not a map")
      assert score == 0.0
    end
  end
end
