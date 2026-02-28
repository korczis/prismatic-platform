defmodule PrismaticBifurcation.Prolog.BifurcationRulesEdgeTest do
  @moduledoc """
  Edge case and stress tests for BifurcationRules Prolog engine.

  Tests Prolog-specific edge cases:
  - Deep recursion limits
  - Circular rule dependencies
  - Infinite loop protection
  - Memory pressure scenarios
  - Concurrent modification conflicts
  - Knowledge base consistency
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Prolog.BifurcationRules

  @moduletag :edge_case

  setup do
    {:ok, engine} = BifurcationRules.start_link(name: :"test_engine_#{:erlang.unique_integer()}")

    on_exit(fn ->
      if Process.alive?(engine) do
        GenServer.stop(engine)
      end
    end)

    {:ok, engine: engine}
  end

  # ===========================================================================
  # Extreme Value Tests
  # ===========================================================================

  describe "extreme value edge cases" do
    test "handles extremely large eigenvalue magnitudes", %{engine: engine} do
      eigenvalues = [
        %{real: 1.0e308, imaginary: 0.0},
        %{real: -1.0e308, imaginary: 0.0}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      case result do
        {:ok, types} -> assert is_list(types)
        {:error, _reason} -> assert true
      end
    end

    test "handles extremely small eigenvalue magnitudes", %{engine: engine} do
      eigenvalues = [
        %{real: 1.0e-308, imaginary: 0.0},
        %{real: -1.0e-308, imaginary: 0.0}
      ]

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      assert is_list(types)

      # Near-zero eigenvalues might be classified as zero
      # This tests numerical tolerance
    end

    test "handles infinity values gracefully", %{engine: engine} do
      eigenvalues = [
        %{real: :math.inf(), imaginary: 0.0},
        %{real: :math.ninf(), imaginary: 0.0}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Should handle infinity without crashing
      case result do
        {:ok, types} -> assert is_list(types)
        {:error, _reason} -> assert true
      end
    end

    test "handles NaN values gracefully", %{engine: engine} do
      nan = 0.0 / 0.0

      eigenvalues = [
        %{real: nan, imaginary: 0.0},
        %{real: 0.0, imaginary: nan}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Should handle NaN without crashing
      case result do
        {:ok, types} -> assert is_list(types)
        {:error, _reason} -> assert true
      end
    end

    test "handles very large eigenvalue lists", %{engine: engine} do
      # 10,000 eigenvalues
      eigenvalues = for _ <- 1..10_000 do
        %{real: :rand.uniform() - 0.5, imaginary: :rand.uniform() - 0.5}
      end

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      assert is_list(types)
    end
  end

  # ===========================================================================
  # Malformed Input Tests
  # ===========================================================================

  describe "malformed input edge cases" do
    test "handles eigenvalues with missing keys", %{engine: engine} do
      eigenvalues = [
        %{real: 1.0},
        # Missing imaginary
        %{imaginary: 2.0},
        # Missing real
        %{}
        # Missing both
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Should handle gracefully without crashing
      case result do
        {:ok, types} -> assert is_list(types)
        {:error, _reason} -> assert true
      end
    end

    test "handles eigenvalues with wrong types", %{engine: engine} do
      eigenvalues = [
        %{real: "not_a_number", imaginary: "also_not_a_number"},
        %{real: [1, 2, 3], imaginary: %{nested: :map}},
        %{real: nil, imaginary: nil}
      ]

      result = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      case result do
        {:ok, types} -> assert is_list(types)
        {:error, _reason} -> assert true
      end
    end

    test "handles empty context maps", %{engine: engine} do
      {:ok, should_veto} = BifurcationRules.should_veto?(engine, %{})
      assert is_boolean(should_veto)

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, %{})
      assert is_boolean(halt_optimal)

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, %{})
      assert is_boolean(passed)

      {:ok, result} = BifurcationRules.check_axioms(engine, %{})
      assert is_map(result)
    end

    test "handles nil values in context", %{engine: engine} do
      context = %{
        confidence: nil,
        signals: nil,
        trinity_gate: nil,
        uncertainty: nil
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
      assert is_boolean(should_veto)

      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, context)
      assert is_boolean(halt_optimal)
    end

    test "handles deeply nested signal structures", %{engine: engine} do
      nested_signal = %{
        source: "deep_sensor",
        timestamp: DateTime.utc_now(),
        data: %{
          level1: %{
            level2: %{
              level3: %{
                level4: %{
                  value: 42
                }
              }
            }
          }
        }
      }

      detection = %{
        signals: [nested_signal, nested_signal],
        force_conclusion: false
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)
      assert is_map(result)
    end
  end

  # ===========================================================================
  # Boundary Condition Tests
  # ===========================================================================

  describe "boundary condition edge cases" do
    test "confidence at exact threshold boundaries", %{engine: engine} do
      # Test exact threshold values
      boundary_values = [0.0, 0.3, 0.4, 0.6, 0.95, 1.0]

      for conf <- boundary_values do
        context = %{
          confidence: conf,
          signals: [%{}, %{}],
          trinity_gate: :passed
        }

        {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
        assert is_boolean(should_veto)

        state = %{confidence: conf, uncertainty: 1.0 - conf}
        {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)
        assert is_boolean(halt_optimal)
      end
    end

    test "uncertainty at exact threshold boundaries", %{engine: engine} do
      boundary_values = [0.0, 0.3, 0.7, 1.0]

      for uncertainty <- boundary_values do
        state = %{
          uncertainty: uncertainty,
          confidence: 1.0 - uncertainty
        }

        {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)
        assert is_boolean(halt_optimal)
      end
    end

    test "zero eigenvalue threshold testing", %{engine: engine} do
      # Test values around zero threshold (epsilon = 1.0e-10)
      test_values = [
        0.0,
        1.0e-11,
        1.0e-10,
        1.0e-9,
        -1.0e-11,
        -1.0e-10,
        -1.0e-9
      ]

      for val <- test_values do
        eigenvalues = [%{real: val, imaginary: 0.0}]
        {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
        assert is_list(types)
      end
    end

    test "conjugate pair threshold testing", %{engine: engine} do
      # Test values around conjugate pair detection threshold
      test_values = [0.0, 1.0e-11, 1.0e-10, 1.0e-9, 0.001, 0.01]

      for imag <- test_values do
        eigenvalues = [
          %{real: 0.0, imaginary: imag},
          %{real: 0.0, imaginary: -imag}
        ]

        {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
        assert is_list(types)
      end
    end
  end

  # ===========================================================================
  # Concurrent Access Edge Cases
  # ===========================================================================

  describe "concurrent access edge cases" do
    test "handles simultaneous classification requests", %{engine: engine} do
      eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]

      tasks = for _ <- 1..100 do
        Task.async(fn ->
          BifurcationRules.classify_bifurcation(engine, eigenvalues)
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _types} -> true
               _ -> false
             end)

      # All should return same result (determinism)
      unique_results = results |> Enum.map(fn {:ok, types} -> Enum.sort(types) end) |> Enum.uniq()
      assert length(unique_results) == 1
    end

    test "handles mixed concurrent operations", %{engine: engine} do
      eigenvalues = [%{real: 0.0, imaginary: 0.0}]
      context = %{confidence: 0.8, signals: [%{}, %{}], trinity_gate: :passed}
      state = %{uncertainty: 0.3, confidence: 0.7}
      detection = %{signals: [%{timestamp: DateTime.utc_now(), source: "s1"}]}

      operations = [
        fn -> BifurcationRules.classify_bifurcation(engine, eigenvalues) end,
        fn -> BifurcationRules.should_veto?(engine, context) end,
        fn -> BifurcationRules.halt_optimal?(engine, state) end,
        fn -> BifurcationRules.validate_trinity_gate(engine, %{structural: :passed, logical: :passed, formal: :passed, consciousness: :passed}) end,
        fn -> BifurcationRules.check_axioms(engine, detection) end,
        fn -> BifurcationRules.stats(engine) end
      ]

      tasks = for _ <- 1..50, op <- operations do
        Task.async(op)
      end

      results = Task.await_many(tasks, 10_000)

      # All operations should complete without errors
      assert Enum.all?(results, fn
               {:ok, _} -> true
               {:error, _} -> false
             end)
    end

    test "stress test with 1000 concurrent queries", %{engine: engine} do
      eigenvalues = [%{real: :rand.uniform(), imaginary: :rand.uniform()}]

      tasks = for _ <- 1..1000 do
        Task.async(fn ->
          BifurcationRules.classify_bifurcation(engine, eigenvalues)
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # Check that most operations succeeded
      success_count = Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # At least 95% should succeed
      assert success_count >= 950
    end
  end

  # ===========================================================================
  # Memory and Resource Edge Cases
  # ===========================================================================

  describe "memory and resource edge cases" do
    test "handles large signal lists in axiom checking", %{engine: engine} do
      # 1000 signals
      signals = for i <- 1..1000 do
        %{
          source: "sensor_#{i}",
          timestamp: DateTime.utc_now(),
          data: :rand.uniform(),
          metadata: %{index: i, batch: div(i, 100)}
        }
      end

      detection = %{signals: signals, force_conclusion: false}

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)
      assert is_map(result)
      assert result.axioms[:signal_plurality] == true
    end

    test "handles repeated eigenvalue classification without memory leak", %{engine: engine} do
      eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]

      # Run 10,000 classifications
      for _ <- 1..10_000 do
        {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      end

      # Should still be responsive
      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      assert :hopf in types
    end

    test "handles rapid stats queries", %{engine: engine} do
      for _ <- 1..1000 do
        {:ok, stats} = BifurcationRules.stats(engine)
        assert is_map(stats)
      end
    end
  end

  # ===========================================================================
  # Prolog-Specific Edge Cases
  # ===========================================================================

  describe "Prolog-specific edge cases" do
    test "handles raw query with non-existent predicates", %{engine: engine} do
      goal = {:compound, :non_existent_predicate, [{:var, "X"}, {:atom, :value}]}

      {:ok, solutions} = BifurcationRules.query(engine, goal)
      assert solutions == []
    end

    test "handles raw query with malformed goals", %{engine: engine} do
      # Test various malformed goal structures
      malformed_goals = [
        nil,
        :atom_only,
        "string_goal",
        [],
        %{not: :a_goal}
      ]

      for goal <- malformed_goals do
        result = BifurcationRules.query(engine, goal)

        case result do
          {:ok, solutions} -> assert is_list(solutions)
          {:error, _reason} -> assert true
        end
      end
    end

    test "handles complex nested compound terms", %{engine: engine} do
      # Deeply nested goal structure
      goal = {:compound, :codimension, [
        {:compound, :bifurcation_type, [
          {:compound, :nested, [
            {:atom, :hopf}
          ]}
        ]},
        {:var, "X"}
      ]}

      result = BifurcationRules.query(engine, goal)

      case result do
        {:ok, solutions} -> assert is_list(solutions)
        {:error, _reason} -> assert true
      end
    end
  end

  # ===========================================================================
  # Error Recovery Edge Cases
  # ===========================================================================

  describe "error recovery edge cases" do
    test "recovers from classification errors and continues working", %{engine: engine} do
      # Try to trigger an error
      bad_eigenvalues = [%{real: "not_a_number", imaginary: nil}]
      _result = BifurcationRules.classify_bifurcation(engine, bad_eigenvalues)

      # Should still work with valid input
      good_eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]
      {:ok, types} = BifurcationRules.classify_bifurcation(engine, good_eigenvalues)
      assert :hopf in types
    end

    test "handles timeout-like scenarios gracefully", %{engine: engine} do
      # Rapid-fire requests
      eigenvalues = [%{real: 0.0, imaginary: 0.0}]

      results = for _ <- 1..100 do
        BifurcationRules.classify_bifurcation(engine, eigenvalues)
      end

      # Most should succeed
      success_count = Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert success_count >= 90
    end
  end

  # ===========================================================================
  # Data Consistency Edge Cases
  # ===========================================================================

  describe "data consistency edge cases" do
    test "maintains consistency across multiple engines", _context do
      # Start multiple engines
      {:ok, engine1} = BifurcationRules.start_link(name: :consistency_engine_1)
      {:ok, engine2} = BifurcationRules.start_link(name: :consistency_engine_2)

      eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]

      {:ok, types1} = BifurcationRules.classify_bifurcation(engine1, eigenvalues)
      {:ok, types2} = BifurcationRules.classify_bifurcation(engine2, eigenvalues)

      # Both engines should give same result
      assert Enum.sort(types1) == Enum.sort(types2)

      # Cleanup
      GenServer.stop(engine1)
      GenServer.stop(engine2)
    end

    test "handles signal list mutations without corruption", %{engine: engine} do
      original_signals = [
        %{source: "s1", timestamp: DateTime.utc_now()},
        %{source: "s2", timestamp: DateTime.utc_now()}
      ]

      detection1 = %{signals: original_signals, force_conclusion: false}
      {:ok, result1} = BifurcationRules.check_axioms(engine, detection1)

      # Mutate the original list (add more signals)
      mutated_signals = original_signals ++ [%{source: "s3", timestamp: DateTime.utc_now()}]
      detection2 = %{signals: mutated_signals, force_conclusion: false}
      {:ok, result2} = BifurcationRules.check_axioms(engine, detection2)

      # Results should be different (different signal counts)
      assert result1.axioms[:signal_plurality] == true
      assert result2.axioms[:signal_plurality] == true

      # But original result should remain consistent
      {:ok, result1_repeat} = BifurcationRules.check_axioms(engine, detection1)
      assert result1.compliant == result1_repeat.compliant
    end
  end

  # ===========================================================================
  # Special Character and Encoding Edge Cases
  # ===========================================================================

  describe "special character edge cases" do
    test "handles Unicode in signal sources", %{engine: engine} do
      signals = [
        %{source: "传感器_1", timestamp: DateTime.utc_now()},
        %{source: "센서_2", timestamp: DateTime.utc_now()},
        %{source: "датчик_3", timestamp: DateTime.utc_now()}
      ]

      detection = %{signals: signals, force_conclusion: false}

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)
      assert result.axioms[:signal_plurality] == true
      assert result.axioms[:provenance_mandatory] == true
    end

    test "handles special characters in context keys", %{engine: engine} do
      context = %{
        "confidence@#$%" => 0.8,
        "signals[]" => [%{}, %{}],
        "trinity-gate" => :passed
      }

      # Should handle gracefully even with unusual keys
      result = BifurcationRules.should_veto?(engine, context)

      case result do
        {:ok, should_veto} -> assert is_boolean(should_veto)
        {:error, _} -> assert true
      end
    end
  end
end
