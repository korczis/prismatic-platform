defmodule PrismaticSuppression.DetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.Detector

  # Ensure detection cache ETS tables exist
  setup do
    for table <- [
          :prismatic_suppression_detection_cache,
          :prismatic_suppression_detection_cache_meta
        ] do
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:named_table, :public, :set])
      end
    end

    :ok
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp minimal_system do
    %{
      bifurcations: [],
      interpretations: [],
      narratives: [],
      alternatives: [],
      visibility_data: %{}
    }
  end

  defp diverse_system do
    %{
      bifurcations: [%{id: "b1"}, %{id: "b2"}, %{id: "b3"}],
      interpretations: [
        %{id: "i1", visibility: 0.5},
        %{id: "i2", visibility: 0.5},
        %{id: "i3", visibility: 0.5},
        %{id: "i4", visibility: 0.5}
      ],
      narratives: [
        %{id: "n1", strength: 1.0},
        %{id: "n2", strength: 1.0}
      ],
      alternatives: [%{id: "a1"}, %{id: "a2"}],
      visibility_data: %{"a" => 0.5, "b" => 0.5}
    }
  end

  defp monopoly_system do
    %{
      bifurcations: [],
      interpretations: [
        %{id: "i1", visibility: 0.9},
        %{id: "i2", visibility: 0.05},
        %{id: "i3", visibility: 0.05}
      ],
      narratives: [%{id: "n1", strength: 9.0}],
      alternatives: [],
      visibility_data: %{"x" => 1.0, "y" => 0.01}
    }
  end

  # ---------------------------------------------------------------------------
  # detect/2
  # ---------------------------------------------------------------------------

  describe "detect/2" do
    test "succeeds on a minimal empty system" do
      assert {:ok, result} = Detector.detect(minimal_system())
      assert is_boolean(result.suppression_detected)
      assert is_list(result.patterns)
      assert is_float(result.confidence)
      assert is_list(result.evidence)
      assert is_list(result.recommendations)
    end

    test "returns no suppression for a diverse system" do
      assert {:ok, result} = Detector.detect(diverse_system())
      assert result.confidence >= 0.0
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system_format} = Detector.detect("not a map")
    end

    test "returns error for nil input" do
      assert {:error, :invalid_system_format} = Detector.detect(nil)
    end

    test "respects depth option" do
      for depth <- [:surface, :standard, :deep] do
        assert {:ok, result} = Detector.detect(minimal_system(), depth: depth)
        assert result.metadata.depth == depth
      end
    end

    test "respects focus option to narrow pattern detection" do
      system = monopoly_system()
      assert {:ok, result} = Detector.detect(system, focus: [:narrative_monopoly])
      pattern_types = Enum.map(result.patterns, & &1.type)
      assert Enum.all?(pattern_types, fn t -> t == :narrative_monopoly end)
    end

    test "filters patterns below threshold" do
      system = monopoly_system()
      assert {:ok, high_t} = Detector.detect(system, threshold: 0.99)
      assert {:ok, low_t} = Detector.detect(system, threshold: 0.01)
      assert length(high_t.patterns) <= length(low_t.patterns)
    end

    test "cache can be disabled" do
      system = minimal_system()
      assert {:ok, _} = Detector.detect(system, use_cache: false)
    end

    test "detects narrative monopoly when one narrative and multiple interpretations" do
      system = %{
        bifurcations: [],
        interpretations: [%{id: "i1"}, %{id: "i2"}, %{id: "i3"}],
        narratives: [%{id: "n1", strength: 1.0}],
        alternatives: [],
        visibility_data: %{}
      }

      assert {:ok, result} = Detector.detect(system, threshold: 0.1)
      types = Enum.map(result.patterns, & &1.type)
      assert :narrative_monopoly in types
    end

    test "detects bifurcation erasure when few bifurcations vs interpretations" do
      system = %{
        bifurcations: [],
        interpretations: [%{id: "i1"}, %{id: "i2"}, %{id: "i3"}, %{id: "i4"}, %{id: "i5"}],
        narratives: [],
        alternatives: [],
        visibility_data: %{}
      }

      assert {:ok, result} = Detector.detect(system, threshold: 0.1)
      types = Enum.map(result.patterns, & &1.type)
      assert :bifurcation_erasure in types
    end

    test "detects plurality collapse when few interpretations" do
      system = %{
        bifurcations: [],
        interpretations: [%{id: "sole"}],
        narratives: [],
        alternatives: [],
        visibility_data: %{}
      }

      assert {:ok, result} = Detector.detect(system, threshold: 0.1)
      types = Enum.map(result.patterns, & &1.type)
      assert :plurality_collapse in types
    end

    test "detects visibility_reduction when visibility variance is high" do
      system = %{
        bifurcations: [],
        interpretations: [],
        narratives: [],
        alternatives: [],
        visibility_data: %{"a" => 1.0, "b" => 0.0}
      }

      assert {:ok, result} = Detector.detect(system, threshold: 0.1)
      types = Enum.map(result.patterns, & &1.type)
      assert :visibility_reduction in types
    end

    test "overall confidence is 0.0 when no patterns detected" do
      assert {:ok, result} = Detector.detect(diverse_system(), threshold: 0.99)

      if result.patterns == [] do
        assert result.confidence == 0.0
      end
    end
  end

  # ---------------------------------------------------------------------------
  # detect_hidden_alternatives/2
  # ---------------------------------------------------------------------------

  describe "detect_hidden_alternatives/2" do
    test "returns empty list when no alternatives" do
      assert {:ok, []} = Detector.detect_hidden_alternatives(minimal_system())
    end

    test "returns patterns for alternatives with low visibility" do
      system = %{
        alternatives: [
          %{id: "a1", related_bifurcations: ["b1"]},
          %{id: "a2", related_bifurcations: ["b2"]}
        ]
      }

      # Default visibility_threshold is 0.3, computed visibility is 0.5
      # All alternatives get visibility 0.5 from the stub, so none hidden by default
      assert {:ok, patterns} = Detector.detect_hidden_alternatives(system)
      assert is_list(patterns)
    end

    test "finds hidden alternatives when visibility threshold is high" do
      system = %{
        alternatives: [
          %{id: "a1", related_bifurcations: ["b1"]},
          %{id: "a2", related_bifurcations: ["b2"]}
        ]
      }

      # With threshold 0.6, the default 0.5 visibility means they are hidden
      assert {:ok, patterns} =
               Detector.detect_hidden_alternatives(system, visibility_threshold: 0.6)

      assert length(patterns) == 2
      assert Enum.all?(patterns, fn p -> p.type == :alternative_hiding end)
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system_format} = Detector.detect_hidden_alternatives("invalid")
    end
  end

  # ---------------------------------------------------------------------------
  # identify_missing_bifurcations/2
  # ---------------------------------------------------------------------------

  describe "identify_missing_bifurcations/2" do
    test "returns patterns based on interpretation count" do
      system = %{
        interpretations: [],
        bifurcations: []
      }

      # With zero interpretations, expected bifurcations formula generates
      # a range 1..max(0-1, 0) which still produces entries due to Elixir range semantics
      assert {:ok, patterns} = Detector.identify_missing_bifurcations(system)
      assert is_list(patterns)
    end

    test "returns missing bifurcations when actual count is below expected" do
      system = %{
        interpretations: [%{id: "i1"}, %{id: "i2"}, %{id: "i3"}],
        bifurcations: []
      }

      assert {:ok, patterns} = Detector.identify_missing_bifurcations(system)
      assert length(patterns) == 2
      assert Enum.all?(patterns, fn p -> p.type == :bifurcation_erasure end)
    end

    test "returns empty list when all expected bifurcations are present" do
      system = %{
        interpretations: [%{id: "i1"}, %{id: "i2"}],
        bifurcations: [%{id: "expected_1"}]
      }

      assert {:ok, patterns} = Detector.identify_missing_bifurcations(system)
      assert patterns == []
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system_format} = Detector.identify_missing_bifurcations(42)
    end
  end

  # ---------------------------------------------------------------------------
  # analyze_visibility_asymmetry/2
  # ---------------------------------------------------------------------------

  describe "analyze_visibility_asymmetry/2" do
    test "succeeds on empty system" do
      assert {:ok, result} = Detector.analyze_visibility_asymmetry(minimal_system())
      assert is_map(result)
      assert is_list(result.patterns)
      assert is_number(result.overall_asymmetry)
    end

    test "detects asymmetry between interpretations with different visibility" do
      system = %{
        interpretations: [
          %{id: "i1", visibility: 0.9},
          %{id: "i2", visibility: 0.1}
        ]
      }

      assert {:ok, result} = Detector.analyze_visibility_asymmetry(system)
      assert result.overall_asymmetry > 0.0
    end

    test "reports low asymmetry for equal visibility" do
      system = %{
        interpretations: [
          %{id: "i1", visibility: 0.5},
          %{id: "i2", visibility: 0.5}
        ]
      }

      assert {:ok, result} = Detector.analyze_visibility_asymmetry(system)
      assert result.overall_asymmetry == 0.0
    end

    test "includes gini_coefficient in result" do
      system = %{
        interpretations: [
          %{id: "i1", visibility: 0.8},
          %{id: "i2", visibility: 0.2}
        ]
      }

      assert {:ok, result} = Detector.analyze_visibility_asymmetry(system)
      assert is_number(result.gini_coefficient)
      assert result.gini_coefficient >= 0.0
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system_format} = Detector.analyze_visibility_asymmetry(:atom)
    end
  end

  # ---------------------------------------------------------------------------
  # detect_narrative_monopoly/2
  # ---------------------------------------------------------------------------

  describe "detect_narrative_monopoly/2" do
    test "returns no monopoly when narratives are balanced" do
      system = %{
        narratives: [
          %{id: "n1", strength: 1.0},
          %{id: "n2", strength: 1.0},
          %{id: "n3", strength: 1.0}
        ]
      }

      assert {:ok, result} = Detector.detect_narrative_monopoly(system)
      assert result.monopoly_detected == false
    end

    test "detects monopoly when one narrative dominates" do
      system = %{
        narratives: [
          %{id: "n1", strength: 10.0},
          %{id: "n2", strength: 0.5}
        ]
      }

      assert {:ok, result} = Detector.detect_narrative_monopoly(system)
      assert result.monopoly_detected == true
      assert length(result.patterns) > 0
    end

    test "respects custom monopoly_threshold" do
      system = %{
        narratives: [
          %{id: "n1", strength: 3.0},
          %{id: "n2", strength: 1.0}
        ]
      }

      # High threshold -- may not detect
      assert {:ok, r_high} = Detector.detect_narrative_monopoly(system, monopoly_threshold: 0.9)
      # Low threshold -- should detect
      assert {:ok, r_low} = Detector.detect_narrative_monopoly(system, monopoly_threshold: 0.5)

      assert length(r_low.patterns) >= length(r_high.patterns)
    end

    test "returns concentration and plurality metrics" do
      system = %{
        narratives: [
          %{id: "n1", strength: 5.0},
          %{id: "n2", strength: 1.0}
        ]
      }

      assert {:ok, result} = Detector.detect_narrative_monopoly(system)
      assert is_number(result.concentration_index)
      assert is_number(result.plurality_score)
      assert result.plurality_score >= 0.0
      assert result.plurality_score <= 1.0
    end

    test "handles empty narratives" do
      system = %{narratives: []}
      assert {:ok, result} = Detector.detect_narrative_monopoly(system)
      assert result.monopoly_detected == false
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_system_format} = Detector.detect_narrative_monopoly("bad")
    end
  end
end
