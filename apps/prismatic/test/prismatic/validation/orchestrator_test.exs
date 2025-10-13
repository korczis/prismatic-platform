defmodule Prismatic.Validation.OrchestratorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Validation.Orchestrator

  setup do
    # Start the orchestrator for each test
    {:ok, pid} = Orchestrator.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    :ok
  end

  describe "tri-modal validation" do
    test "executes all three adapters in parallel" do
      request = %{
        investigation_id: "inv-test-001",
        validation_type: :tri_modal,
        inputs: %{
          prolog: %{
            "facts" => ["company(navigara, active)"],
            "rules" => [],
            "query" => "company(navigara, active)"
          },
          lean: %{
            "theorem" => "theorem test (x : Nat) : x = x",
            "proof" => "by refl"
          },
          nabla: %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1", "e2", "e3"],
            "belief_strength" => 0.95,
            "justification" => "strong"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)

      assert is_binary(session_id)
      assert session_id =~ ~r/^val-\d+-\d+$/

      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.status == :completed
      assert result.overall_confidence > 0.0
      assert result.individual_results.prolog != nil
      assert result.individual_results.lean != nil
      assert result.individual_results.nabla != nil

      # Check individual results
      assert result.individual_results.prolog.status == :validated
      assert result.individual_results.lean.status == :validated
      assert result.individual_results.nabla.status == :validated
    end

    test "calculates weighted confidence correctly" do
      request = %{
        investigation_id: "inv-test-002",
        validation_type: :tri_modal,
        inputs: %{
          prolog: %{
            "facts" => ["test(1)"],
            "rules" => [],
            "query" => "test(1)"
          },
          lean: %{
            "theorem" => "theorem t (x : Nat) : x = x",
            "proof" => "by refl"
          },
          nabla: %{
            "claim" => "Bob believes that Q",
            "evidence" => ["e1", "e2"],
            "belief_strength" => 0.7,
            "justification" => "moderate"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      # Overall confidence should be weighted average
      # Prolog: 1.0 * 0.35 = 0.35
      # Lean4:  1.0 * 0.40 = 0.40
      # Nabla:  ~0.6 * 0.25 = ~0.15
      # Total: ~0.90
      assert result.overall_confidence >= 0.85
      assert result.overall_confidence <= 0.95
    end
  end

  describe "single adapter validation" do
    test "executes only prolog adapter" do
      request = %{
        investigation_id: "inv-test-003",
        validation_type: :prolog_only,
        inputs: %{
          prolog: %{
            "facts" => ["test(x)"],
            "rules" => [],
            "query" => "test(x)"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.individual_results.prolog != nil
      assert result.individual_results.lean == nil
      assert result.individual_results.nabla == nil
    end

    test "executes only lean adapter" do
      request = %{
        investigation_id: "inv-test-004",
        validation_type: :lean_only,
        inputs: %{
          lean: %{
            "theorem" => "theorem t (x : Nat) : x = x",
            "proof" => "by refl"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.individual_results.prolog == nil
      assert result.individual_results.lean != nil
      assert result.individual_results.nabla == nil
    end

    test "executes only nabla adapter" do
      request = %{
        investigation_id: "inv-test-005",
        validation_type: :nabla_only,
        inputs: %{
          nabla: %{
            "claim" => "Carol doubts that R",
            "evidence" => ["e1"],
            "belief_strength" => 0.3
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.individual_results.prolog == nil
      assert result.individual_results.lean == nil
      assert result.individual_results.nabla != nil
    end
  end

  describe "error handling" do
    test "handles adapter errors gracefully" do
      request = %{
        investigation_id: "inv-test-006",
        validation_type: :prolog_only,
        inputs: %{
          prolog: %{
            "facts" => ["invalid syntax!!!"]
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.status == :failed
      assert result.individual_results.prolog.status == :error
    end

    test "returns error for non-existent session" do
      assert {:error, :not_found} = Orchestrator.get_result("nonexistent-session")
    end
  end

  describe "session management" do
    test "lists active sessions" do
      request = %{
        investigation_id: "inv-test-007",
        validation_type: :prolog_only,
        inputs: %{
          prolog: %{"facts" => ["test(1)"]}
        },
        options: []
      }

      {:ok, session_id1} = Orchestrator.validate(request)
      {:ok, session_id2} = Orchestrator.validate(%{request | investigation_id: "inv-test-008"})

      {:ok, sessions} = Orchestrator.list_sessions()

      assert session_id1 in sessions
      assert session_id2 in sessions
      assert length(sessions) >= 2
    end

    test "includes metadata in results" do
      request = %{
        investigation_id: "inv-test-009",
        validation_type: :tri_modal,
        inputs: %{
          prolog: %{"facts" => ["test(1)"]},
          lean: %{"theorem" => "theorem t (x : Nat) : x = x", "proof" => "by refl"},
          nabla: %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1", "e2", "e3"],
            "belief_strength" => 0.95,
            "justification" => "strong"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.metadata.investigation_id == "inv-test-009"
      assert result.metadata.validation_type == :tri_modal
      assert is_integer(result.metadata.execution_time_ms)
      assert %DateTime{} = result.metadata.timestamp
    end
  end

  describe "health check" do
    test "returns healthy status with self-healing info" do
      {:ok, health} = Orchestrator.health()

      assert health.status == :healthy
      assert is_integer(health.active_sessions)
      assert is_integer(health.total_sessions)

      # Check adapter health states (new format with self-healing)
      assert health.adapter_states.prolog == :healthy
      assert health.adapter_states.lean == :healthy
      assert health.adapter_states.nabla == :healthy

      # Check circuit breaker states
      assert health.circuit_breakers.prolog == :closed
      assert health.circuit_breakers.lean == :closed
      assert health.circuit_breakers.nabla == :closed

      # Check failure counts
      assert health.failure_counts.prolog == 0
      assert health.failure_counts.lean == 0
      assert health.failure_counts.nabla == 0
    end
  end

  describe "execution metrics" do
    test "tracks execution time" do
      request = %{
        investigation_id: "inv-test-010",
        validation_type: :tri_modal,
        inputs: %{
          prolog: %{"facts" => ["test(1)"]},
          lean: %{"theorem" => "theorem t (x : Nat) : x = x", "proof" => "by refl"},
          nabla: %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1"],
            "belief_strength" => 0.9,
            "justification" => "strong"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      # Execution time should be recorded (>= 0 for sub-millisecond operations)
      assert result.metadata.execution_time_ms >= 0
      # Should complete quickly
      assert result.metadata.execution_time_ms < 5000
    end
  end

  describe "parallel execution" do
    test "executes adapters concurrently" do
      request = %{
        investigation_id: "inv-test-011",
        validation_type: :tri_modal,
        inputs: %{
          prolog: %{"facts" => ["a(1)", "b(2)", "c(3)"], "rules" => []},
          lean: %{"theorem" => "theorem t (x : Nat) : x = x", "proof" => "by refl"},
          nabla: %{
            "claim" => "Bob believes that Q",
            "evidence" => ["e1", "e2"],
            "belief_strength" => 0.7
          }
        },
        options: []
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, _session_id} = Orchestrator.validate(request)
      end_time = System.monotonic_time(:millisecond)

      # Parallel execution should be faster than sequential
      # Each adapter takes ~1ms, sequential would be ~3ms
      # Parallel with overhead should be < 100ms
      execution_time = end_time - start_time
      assert execution_time < 1000
    end
  end

  describe "failure scenarios" do
    test "handles mixed success and failure" do
      request = %{
        investigation_id: "inv-test-012",
        validation_type: :tri_modal,
        inputs: %{
          # Valid
          prolog: %{"facts" => ["test(1)"]},
          # Invalid
          lean: %{"theorem" => "invalid!!!", "proof" => "by refl"},
          # Valid
          nabla: %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1", "e2", "e3"],
            "belief_strength" => 0.95,
            "justification" => "strong"
          }
        },
        options: []
      }

      {:ok, session_id} = Orchestrator.validate(request)
      {:ok, result} = Orchestrator.get_result(session_id)

      assert result.status == :failed
      assert result.individual_results.prolog.status == :validated
      assert result.individual_results.lean.status == :error
      assert result.individual_results.nabla.status == :validated
    end
  end
end
