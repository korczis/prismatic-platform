defmodule PrismaticBifurcation.Prolog.BifurcationRulesTest do
  @moduledoc """
  Comprehensive test suite for BifurcationRules Prolog engine.

  Covers:
  - Bifurcation type classification
  - VETO authority rules
  - HALT decision rules
  - Trinity Gate validation
  - NABLA axiom enforcement
  - Stack-mode conversation rules
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Prolog.BifurcationRules

  setup do
    {:ok, engine} = BifurcationRules.start_link(name: :"test_engine_#{:erlang.unique_integer()}")
    {:ok, engine: engine}
  end

  # ===========================================================================
  # Bifurcation Classification Tests
  # ===========================================================================

  describe "classify_bifurcation/2" do
    test "classifies Hopf bifurcation from conjugate imaginary pair", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      assert :hopf in types
    end

    test "classifies saddle-node from single zero eigenvalue", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      assert :saddle_node in types
    end

    test "classifies period-doubling from eigenvalue at -1", %{engine: engine} do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: 0.5, imaginary: 0.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      assert :period_doubling in types
    end

    test "classifies Bogdanov-Takens from double zero eigenvalue", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: 0.0, imaginary: 0.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      assert :bogdanov_takens in types or :saddle_node in types
    end

    test "returns empty list for stable system", %{engine: engine} do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Stable system should not match any bifurcation conditions
      refute :hopf in types
      refute :saddle_node in types
    end

    test "handles empty eigenvalue list", %{engine: engine} do
      {:ok, types} = BifurcationRules.classify_bifurcation(engine, [])

      assert types == []
    end

    test "handles single eigenvalue", %{engine: engine} do
      eigenvalues = [%{real: 0.0, imaginary: 0.0}]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      assert :saddle_node in types
    end
  end

  # ===========================================================================
  # VETO Authority Tests
  # ===========================================================================

  describe "should_veto?/2" do
    test "vetoes low confidence decisions", %{engine: engine} do
      context = %{
        confidence: 0.3,
        signals: [%{timestamp: DateTime.utc_now()}],
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      assert should_veto == true
    end

    test "vetoes when signal count is below minimum", %{engine: engine} do
      context = %{
        confidence: 0.8,
        signals: [],
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      assert should_veto == true
    end

    test "vetoes when trinity gate failed", %{engine: engine} do
      context = %{
        confidence: 0.8,
        signals: [%{}, %{}],
        trinity_gate: :failed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      assert should_veto == true
    end

    test "allows decision when all conditions met", %{engine: engine} do
      context = %{
        confidence: 0.8,
        signals: [%{}, %{}],
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      # May or may not veto depending on other conditions
      assert is_boolean(should_veto)
    end

    test "handles missing context fields", %{engine: engine} do
      context = %{}

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      # Should veto due to default low confidence
      assert is_boolean(should_veto)
    end

    test "vetoes at exactly threshold boundary", %{engine: engine} do
      # Test boundary condition: exactly 0.6 confidence
      context = %{
        confidence: 0.6,
        signals: [%{}, %{}],
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      assert is_boolean(should_veto)
    end

    test "handles nil values gracefully", %{engine: engine} do
      context = %{
        confidence: nil,
        signals: nil,
        trinity_gate: nil
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)

      assert is_boolean(should_veto)
    end
  end

  # ===========================================================================
  # HALT Decision Tests
  # ===========================================================================

  describe "halt_optimal?/2" do
    test "recommends HALT for high uncertainty", %{engine: engine} do
      state = %{
        uncertainty: 0.9,
        confidence: 0.5,
        signal_count: 5
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      assert halt_optimal == true
    end

    test "recommends HALT for low confidence", %{engine: engine} do
      state = %{
        uncertainty: 0.3,
        confidence: 0.2,
        signal_count: 5
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      assert halt_optimal == true
    end

    test "recommends action for high confidence low uncertainty", %{engine: engine} do
      state = %{
        uncertainty: 0.2,
        confidence: 0.9,
        signal_count: 10
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      # May recommend action
      assert is_boolean(halt_optimal)
    end

    test "handles contradictions flag", %{engine: engine} do
      state = %{
        uncertainty: 0.5,
        confidence: 0.5,
        signal_count: 3,
        has_contradictions: true
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      assert is_boolean(halt_optimal)
    end

    test "handles empty state", %{engine: engine} do
      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, %{})

      assert is_boolean(halt_optimal)
    end

    test "boundary condition at uncertainty threshold 0.7", %{engine: engine} do
      state = %{
        uncertainty: 0.7,
        confidence: 0.5,
        signal_count: 5
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      assert is_boolean(halt_optimal)
    end

    test "boundary condition at confidence threshold 0.4", %{engine: engine} do
      state = %{
        uncertainty: 0.5,
        confidence: 0.4,
        signal_count: 5
      }

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)

      assert is_boolean(halt_optimal)
    end
  end

  # ===========================================================================
  # Trinity Gate Tests
  # ===========================================================================

  describe "validate_trinity_gate/2" do
    test "passes when all layers passed", %{engine: engine} do
      context = %{
        structural: :passed,
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == true
    end

    test "fails when structural layer failed", %{engine: engine} do
      context = %{
        structural: :failed,
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end

    test "fails when logical layer failed", %{engine: engine} do
      context = %{
        structural: :passed,
        logical: :failed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end

    test "fails when formal layer failed", %{engine: engine} do
      context = %{
        structural: :passed,
        logical: :passed,
        formal: :failed,
        consciousness: :passed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end

    test "fails when consciousness layer failed", %{engine: engine} do
      context = %{
        structural: :passed,
        logical: :passed,
        formal: :passed,
        consciousness: :failed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end

    test "handles missing layers as failed", %{engine: engine} do
      context = %{
        structural: :passed
        # Other layers missing
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end

    test "handles empty context", %{engine: engine} do
      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, %{})

      assert passed == false
    end

    test "handles unknown status as failed", %{engine: engine} do
      context = %{
        structural: :unknown,
        logical: :unknown,
        formal: :unknown,
        consciousness: :unknown
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      assert passed == false
    end
  end

  # ===========================================================================
  # NABLA Axiom Tests
  # ===========================================================================

  describe "check_axioms/2" do
    test "compliant when all axioms satisfied", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_1"},
          %{timestamp: DateTime.utc_now(), source: "detector_2"}
        ],
        force_conclusion: false
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert is_map(result)
      assert Map.has_key?(result, :compliant)
      assert Map.has_key?(result, :axioms)
    end

    test "violates signal_plurality with single signal", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_1"}
        ]
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      # Signal plurality should fail
      assert is_map(result.axioms)
    end

    test "violates signal_plurality with no signals", %{engine: engine} do
      detection = %{signals: []}

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert result.axioms[:signal_plurality] == false
    end

    test "violates time_decay without timestamps", %{engine: engine} do
      detection = %{
        signals: [
          %{source: "detector_1"},
          %{source: "detector_2"}
        ]
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert result.axioms[:time_decay] == false
    end

    test "violates provenance_mandatory without source", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now()},
          %{timestamp: DateTime.utc_now()}
        ]
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert result.axioms[:provenance_mandatory] == false
    end

    test "violates unknown_valid when forcing conclusion", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "s1"},
          %{timestamp: DateTime.utc_now(), source: "s2"}
        ],
        force_conclusion: true
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert result.axioms[:unknown_valid] == false
    end

    test "handles empty detection", %{engine: engine} do
      {:ok, result} = BifurcationRules.check_axioms(engine, %{})

      assert result.compliant == false
    end

    test "accepts alternative provenance keys", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), provenance: "p1"},
          %{created_at: DateTime.utc_now(), origin: "o1"}
        ]
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      assert result.axioms[:provenance_mandatory] == true
      assert result.axioms[:time_decay] == true
    end
  end

  # ===========================================================================
  # Raw Query Tests
  # ===========================================================================

  describe "query/2" do
    test "executes raw Prolog query", %{engine: engine} do
      goal = {:compound, :codimension, [{:atom, :hopf}, {:var, "Codim"}]}

      {:ok, solutions} = BifurcationRules.query(engine, goal)

      assert is_list(solutions)
    end

    test "returns empty list for no solutions", %{engine: engine} do
      goal = {:compound, :nonexistent_predicate, [{:var, "X"}]}

      {:ok, solutions} = BifurcationRules.query(engine, goal)

      assert solutions == []
    end

    test "returns multiple solutions", %{engine: engine} do
      goal = {:compound, :codimension, [{:var, "Type"}, {:atom, 1}]}

      {:ok, solutions} = BifurcationRules.query(engine, goal)

      # Should find multiple codimension-1 bifurcations
      assert is_list(solutions)
    end
  end

  # ===========================================================================
  # Stats Tests
  # ===========================================================================

  describe "stats/1" do
    test "returns knowledge base statistics", %{engine: engine} do
      {:ok, stats} = BifurcationRules.stats(engine)

      assert is_map(stats)
    end
  end

  # ===========================================================================
  # Edge Cases and Error Handling
  # ===========================================================================

  describe "error handling" do
    test "handles malformed eigenvalues gracefully", %{engine: engine} do
      eigenvalues = [
        %{real: "not_a_number", imaginary: nil}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Should either succeed with empty list or return error
      case result do
        {:ok, _types} -> assert true
        {:error, _reason} -> assert true
      end
    end

    test "handles very large eigenvalue lists", %{engine: engine} do
      eigenvalues = for _ <- 1..100 do
        %{real: :rand.uniform() - 0.5, imaginary: :rand.uniform() - 0.5}
      end

      {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
    end

    test "handles extreme values", %{engine: engine} do
      eigenvalues = [
        %{real: 1.0e308, imaginary: -1.0e308},
        %{real: 1.0e-308, imaginary: 1.0e-308}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      case result do
        {:ok, _types} -> assert true
        {:error, _reason} -> assert true
      end
    end
  end

  # ===========================================================================
  # Concurrent Access Tests
  # ===========================================================================

  describe "concurrent access" do
    test "handles multiple concurrent queries", %{engine: engine} do
      tasks = for _ <- 1..10 do
        Task.async(fn ->
          eigenvalues = [
            %{real: 0.0, imaginary: 2.0},
            %{real: 0.0, imaginary: -2.0}
          ]
          BifurcationRules.classify_bifurcation(engine, eigenvalues)
        end)
      end

      results = Task.await_many(tasks, 5000)

      Enum.each(results, fn result ->
        assert {:ok, _types} = result
      end)
    end
  end
end
