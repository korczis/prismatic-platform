defmodule Prismatic.Agents.Validation.Lean4AgentTest do
  use ExUnit.Case, async: true

  alias Prismatic.Agents.Validation.Lean4Agent
  alias Prismatic.Agents.Validation.Lean4Engine

  @moduletag :lean4_validation

  describe "Lean4Agent initialization" do
    test "starts successfully with valid configuration" do
      opts = [
        agent_id: "test_lean4_agent_#{System.unique_integer()}",
        consciousness_level: :l6_abstraction,
        library_path: "test/fixtures/lean4/libraries"
      ]

      # Mock the Lean4Engine to avoid requiring actual Lean 4 installation
      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0, proof_count: 0}} end
      ] do
        assert {:ok, state} = Lean4Agent.init(opts)
        assert Map.has_key?(state, :custom_state)

        custom_state = state.custom_state
        assert custom_state.consciousness_level == :l6_abstraction
        assert custom_state.verification_count == 0
        assert is_pid(custom_state.lean4_engine)
      end
    end

    test "fails gracefully when Lean 4 engine cannot start" do
      opts = [agent_id: "failing_lean4_agent_#{System.unique_integer()}"]

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:error, :lean4_not_found} end
      ] do
        assert {:error, :lean4_not_found} = Lean4Agent.init(opts)
      end
    end

    test "adapts memory and search depth based on consciousness level" do
      high_consciousness_opts = [
        agent_id: "high_consciousness_#{System.unique_integer()}",
        consciousness_level: :l12_singularity
      ]

      with_mock Lean4Engine, [
        start_link: fn opts ->
          # Verify high consciousness level gets more resources
          assert Keyword.get(opts, :memory_limit) == 2 * 1024 * 1024 * 1024  # 2GB
          assert Keyword.get(opts, :max_search_depth) == 20
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        assert {:ok, _state} = Lean4Agent.init(high_consciousness_opts)
      end
    end
  end

  describe "agent capabilities" do
    test "returns correct capabilities list" do
      capabilities = Lean4Agent.get_capabilities()

      expected_capabilities = [
        "formal_proof",
        "theorem_verification",
        "type_checking",
        "proof_synthesis",
        "compliance_verification"
      ]

      assert capabilities == expected_capabilities
    end
  end

  describe "theorem verification" do
    setup do
      agent_id = "test_theorem_verifier_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "verifies simple mathematical theorem", %{agent_state: state} do
      theorem = "theorem add_zero (n : ℕ) : n + 0 = n := by simp"

      task = %{
        type: "verify_theorem",
        theorem: theorem,
        domain: "financial_math",
        verification_requirements: %{
          "generate_certificate" => true,
          "check_types" => true
        }
      }

      with_mock Lean4Engine, [
        verify_theorem: fn _engine, _theorem, _opts ->
          {:ok, %{
            status: :verified,
            theorem_name: "add_zero",
            type_signature: "ℕ → Prop",
            proof_certificate: %{theorem_name: "add_zero", verified_at: DateTime.utc_now()},
            verification_time_ms: 150
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.theorem_name == "add_zero"
        assert result.verification_status == :verified
        assert result.domain == "financial_math"
        assert %DateTime{} = result.verified_at
      end
    end

    test "handles theorem verification failure gracefully", %{agent_state: state} do
      invalid_theorem = "theorem invalid : 1 = 2 := by sorry"

      task = %{
        type: "verify_theorem",
        theorem: invalid_theorem,
        domain: "general"
      }

      with_mock Lean4Engine, [
        verify_theorem: fn _engine, _theorem, _opts ->
          {:error, :proof_failed}
        end
      ] do
        assert {:error, :proof_failed, _state} = Lean4Agent.handle_task(task, state)
      end
    end
  end

  describe "proof synthesis" do
    setup do
      agent_id = "test_proof_synthesizer_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "synthesizes proof for simple proposition", %{agent_state: state} do
      task = %{
        type: "synthesize_proof",
        proposition: "∀ x : ℕ, x + 0 = x",
        domain: "financial_math",
        tactics: ["simp", "ring"],
        max_depth: 5
      }

      with_mock Lean4Engine, [
        synthesize_proof: fn _engine, _proposition, opts ->
          assert Keyword.get(opts, :tactics) == ["simp", "ring"]
          assert Keyword.get(opts, :max_depth) == 5
          {:ok, %{
            proposition: "∀ x : ℕ, x + 0 = x",
            proof: "by simp",
            tactics_used: ["simp"],
            search_depth: 1,
            synthesis_time_ms: 50
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.proposition == "∀ x : ℕ, x + 0 = x"
        assert result.proof == "by simp"
        assert result.tactics_used == ["simp"]
        assert result.domain == "financial_math"
      end
    end

    test "uses domain-specific tactics when none provided", %{agent_state: state} do
      task = %{
        type: "synthesize_proof",
        proposition: "2 + 2 = 4",
        domain: "financial_math"
      }

      with_mock Lean4Engine, [
        synthesize_proof: fn _engine, _proposition, opts ->
          # Should use financial math tactics
          tactics = Keyword.get(opts, :tactics, [])
          assert "norm_num" in tactics
          assert "ring" in tactics
          {:ok, %{
            proposition: "2 + 2 = 4",
            proof: "by norm_num",
            tactics_used: ["norm_num"],
            search_depth: 1,
            synthesis_time_ms: 25
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.proof == "by norm_num"
      end
    end
  end

  describe "type checking" do
    setup do
      agent_id = "test_type_checker_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "performs type checking on expression", %{agent_state: state} do
      task = %{
        type: "check_types",
        expression: "2 + 2",
        expected_type: "ℕ"
      }

      with_mock Lean4Engine, [
        check_types: fn _engine, expression, expected_type ->
          assert expression == "2 + 2"
          assert expected_type == "ℕ"
          {:ok, %{
            expression: "2 + 2",
            type: "ℕ",
            well_typed: true,
            expected_type: "ℕ",
            type_matches: true
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.expression == "2 + 2"
        assert result.type == "ℕ"
        assert result.well_typed == true
        assert result.type_matches == true
      end
    end

    test "detects type mismatches", %{agent_state: state} do
      task = %{
        type: "check_types",
        expression: "true",
        expected_type: "ℕ"
      }

      with_mock Lean4Engine, [
        check_types: fn _engine, _expression, _expected_type ->
          {:ok, %{
            expression: "true",
            type: "Bool",
            well_typed: true,
            expected_type: "ℕ",
            type_matches: false
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.type_matches == false
        assert result.type == "Bool"
        assert result.expected_type == "ℕ"
      end
    end
  end

  describe "compliance validation" do
    setup do
      agent_id = "test_compliance_validator_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "validates GDPR compliance assertions", %{agent_state: state} do
      assertions = [
        "data_subject_consent_obtained(user_123)",
        "data_processing_lawful_basis(legitimate_interest)",
        "data_retention_period_compliant(user_123, 24_months)"
      ]

      task = %{
        type: "validate_compliance",
        assertions: assertions,
        domain: "gdpr"
      }

      with_mock Lean4Engine, [
        validate_compliance: fn _engine, _assertions, domain ->
          assert domain == "gdpr"
          {:ok, %{
            domain: "gdpr",
            assertions_count: 3,
            valid_assertions: 3,
            invalid_assertions: 0,
            compliance_status: :compliant,
            violations: [],
            confidence: 1.0
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.domain == "gdpr"
        assert result.compliance_status == :compliant
        assert result.valid_assertions == 3
        assert result.violations == []
      end
    end

    test "detects compliance violations", %{agent_state: state} do
      assertions = [
        "data_subject_consent_obtained(user_456)",
        "data_processing_without_basis(user_456)"
      ]

      task = %{
        type: "validate_compliance",
        assertions: assertions,
        domain: "gdpr"
      }

      with_mock Lean4Engine, [
        validate_compliance: fn _engine, _assertions, _domain ->
          {:ok, %{
            domain: "gdpr",
            assertions_count: 2,
            valid_assertions: 1,
            invalid_assertions: 1,
            compliance_status: :non_compliant,
            violations: ["data_processing_without_basis(user_456)"],
            confidence: 0.5
          }}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.compliance_status == :non_compliant
        assert result.violations == ["data_processing_without_basis(user_456)"]
        assert result.confidence == 0.5
      end
    end
  end

  describe "investigation verification" do
    setup do
      agent_id = "test_investigation_verifier_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "verifies investigation findings formally", %{agent_state: state} do
      findings = [
        %{type: "person", name: "alice", attributes: %{age: 30, location: "prague"}},
        %{type: "transaction", from: "alice", to: "bob", amount: 1000, date: "2024-01-01"},
        %{type: "connection", from: "alice", to: "bob", relation: "colleague"}
      ]

      task = %{
        type: "verify_investigation",
        investigation_id: "inv_#{System.unique_integer()}",
        findings: findings,
        verification_requirements: %{
          "formal_verification" => true,
          "min_confidence" => 0.8
        }
      }

      with_mock Lean4Engine, [
        verify_theorem: fn _engine, _theorem, _opts ->
          {:ok, %{status: :verified, theorem_name: "assertion_check"}}
        end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.investigation_id == task.investigation_id
        assert result.findings_count == 3
        assert result.formal_assertions_count == 3
        assert result.verification_status == :all_verified
      end
      end
    end
  end

  describe "theorem library management" do
    setup do
      agent_id = "test_library_manager_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "loads theorem library successfully", %{agent_state: state} do
      task = %{
        type: "load_theorem_library",
        library_name: "advanced_financial_math",
        domain: "financial_math",
        force_reload: false
      }

      with_mock Lean4Engine, [
        load_library: fn _engine, library_name, _opts ->
          assert library_name == "advanced_financial_math"
          :ok
        end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 150}} end
      ] do
        assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state)
        assert result.library_name == "advanced_financial_math"
        assert result.domain == "financial_math"
        assert result.status == :loaded
        assert result.theorem_count == 150
      end
    end

    test "handles already loaded library", %{agent_state: state} do
      # Pre-populate the theorem libraries
      custom_state = %{
        state.custom_state |
        theorem_libraries: %{"financial_math" => 100}
      }
      state_with_library = %{state | custom_state: custom_state}

      task = %{
        type: "load_theorem_library",
        library_name: "financial_mathematics",
        domain: "financial_math",
        force_reload: false
      }
      }

      assert {:ok, result, _new_state} = Lean4Agent.handle_task(task, state_with_library)
      assert result.status == :already_loaded
      assert result.theorem_count == 100
    end
  end

  describe "health monitoring" do
    setup do
      agent_id = "test_health_monitor_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "reports healthy status when engine is operational", %{agent_state: state} do
      with_mock Lean4Engine, [
        get_stats: fn _engine ->
          {:ok, %{
            theorem_count: 150,
            proof_count: 89,
            verification_count: 234,
            error_count: 3,
            loaded_libraries: ["financial_math", "legal_reasoning"],
            uptime_seconds: 3600,
            memory_usage: 128_000_000,
            performance_stats: %{
              verification: %{avg_time_ms: 245.7}
            }
          }}
        end
      ] do
        assert {:ok, health} = Lean4Agent.health_check(state)

        assert health.status == :healthy
        assert health.lean4_engine == :operational
        assert health.verification_count == 0  # Agent's own count
        assert health.consciousness_level in [
          :l1_reaction, :l2_pattern, :l3_prediction, :l4_reflection,
          :l5_meta_reflection, :l6_abstraction, :l7_transposition,
          :l8_epistemic_resonance, :l9_self_recursive, :l10_trans_ontological,
          :l11_annihilation, :l12_singularity
        ]
        assert Map.has_key?(health, :engine_stats)
        assert Map.has_key?(health, :performance_metrics)
      end
    end

    test "reports unhealthy status when engine fails", %{agent_state: state} do
      with_mock Lean4Engine, [
        get_stats: fn _engine -> {:error, :engine_crashed} end
      ] do
        assert {:error, {:lean4_engine_unhealthy, :engine_crashed}} =
          Lean4Agent.health_check(state)
      end
    end
  end

  describe "error handling" do
    setup do
      agent_id = "test_error_handler_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "handles unsupported task types gracefully", %{agent_state: state} do
      task = %{
        type: "unsupported_task_type",
        data: "some data"
      }

      assert {:error, {:unsupported_task_type, "unsupported_task_type"}, _state} =
        Lean4Agent.handle_task(task, state)
    end

    test "handles engine errors gracefully", %{agent_state: state} do
      task = %{
        type: "verify_theorem",
        theorem: "theorem test : True := by trivial"
      }

      with_mock Lean4Engine, [
        verify_theorem: fn _engine, _theorem, _opts ->
          {:error, :engine_timeout}
        end
      ] do
        assert {:error, :engine_timeout, _state} = Lean4Agent.handle_task(task, state)
      end
    end
  end

  describe "consciousness level adaptation" do
    test "adapts verification strategies based on consciousness level" do
      # Test L6 (standard) consciousness level
      with_mock Lean4Engine, [
        start_link: fn opts ->
          assert Keyword.get(opts, :max_search_depth) == 8
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state_l6} = Lean4Agent.init(
          agent_id: "test_l6_#{System.unique_integer()}",
          consciousness_level: :l6_abstraction
        )
        assert state_l6.custom_state.consciousness_level == :l6_abstraction
      end

      # Test L12 (singularity) consciousness level
      with_mock Lean4Engine, [
        start_link: fn opts ->
          assert Keyword.get(opts, :max_search_depth) == 20
          assert Keyword.get(opts, :memory_limit) == 2 * 1024 * 1024 * 1024  # 2GB
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state_l12} = Lean4Agent.init(
          agent_id: "test_l12_#{System.unique_integer()}",
          consciousness_level: :l12_singularity
        )
        assert state_l12.custom_state.consciousness_level == :l12_singularity
      end
    end
  end

  describe "performance metrics" do
    setup do
      agent_id = "test_performance_#{System.unique_integer()}"

      with_mock Lean4Engine, [
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{theorem_count: 0}} end
      ] do
        {:ok, state} = Lean4Agent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "tracks performance metrics correctly", %{agent_state: state} do
      # Execute multiple verification tasks
      tasks = [
        %{type: "verify_theorem", theorem: "theorem t1 : True := by trivial"},
        %{type: "synthesize_proof", proposition: "True"},
        %{type: "check_types", expression: "true"}
      ]

      with_mocks([
        {Lean4Engine, [], [
          verify_theorem: fn _engine, _theorem, _opts ->
            {:ok, %{status: :verified, theorem_name: "t1", verification_time_ms: 100}}
          end,
          synthesize_proof: fn _engine, _proposition, _opts ->
            {:ok, %{proposition: "True", proof: "by trivial", synthesis_time_ms: 50}}
          end,
          check_types: fn _engine, _expression, _expected_type ->
            {:ok, %{expression: "true", type: "Bool", well_typed: true}}
          end
        ]}
      ]) do
        final_state = Enum.reduce(tasks, state, fn task, current_state ->
          case Lean4Agent.handle_task(task, current_state) do
            {:ok, _result, new_state} -> new_state
            {:error, _reason, new_state} -> new_state
          end
        end)

        # Check that metrics were updated
        custom_state = final_state.custom_state
        assert custom_state.verification_count >= 1
        assert custom_state.proof_synthesis_count >= 1
        assert custom_state.type_check_count >= 1
        assert Map.has_key?(custom_state.performance_metrics, :verification)
        assert Map.has_key?(custom_state.performance_metrics, :synthesis)
        assert Map.has_key?(custom_state.performance_metrics, :type_check)
      end
    end
  end

  # Helper function to create mock for multiple modules
  defp with_mocks(mocks, test_func) do
    Enum.reduce(mocks, test_func, fn {module, opts, functions}, acc ->
      fn -> with_mock(module, opts, functions, acc) end
    end).()
  end
end
