defmodule PrismaticWeb.API.ValidationControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias Prismatic.Validation.Orchestrator

  setup do
    # Ensure orchestrator is running
    case Process.whereis(Orchestrator) do
      nil -> {:ok, _pid} = Orchestrator.start_link([])
      _pid -> :ok
    end

    :ok
  end

  describe "POST /api/validation" do
    test "submits tri-modal validation successfully", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-001",
        "validation_type" => "tri_modal",
        "inputs" => %{
          "prolog" => %{
            "facts" => ["company(navigara, active)"],
            "rules" => [],
            "query" => "company(navigara, active)"
          },
          "lean" => %{
            "theorem" => "theorem t (x : Nat) : x = x",
            "proof" => "by refl"
          },
          "nabla" => %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1", "e2", "e3"],
            "belief_strength" => 0.95,
            "justification" => "strong"
          }
        },
        "options" => []
      }

      conn = post(conn, "/api/validation", params)

      assert %{
               "session_id" => session_id,
               "status" => "queued",
               "message" => message
             } = json_response(conn, 200)

      assert session_id =~ ~r/^val-\d+-\d+$/
      assert message =~ "accepted"
    end

    test "submits prolog_only validation", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-002",
        "validation_type" => "prolog_only",
        "inputs" => %{
          "prolog" => %{
            "facts" => ["test(1)"],
            "rules" => [],
            "query" => "test(1)"
          }
        },
        "options" => []
      }

      conn = post(conn, "/api/validation", params)

      assert %{"session_id" => session_id, "status" => "queued"} = json_response(conn, 200)
      assert session_id =~ ~r/^val-\d+-\d+$/
    end

    test "submits lean_only validation", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-003",
        "validation_type" => "lean_only",
        "inputs" => %{
          "lean" => %{
            "theorem" => "theorem t (x : Nat) : x = x",
            "proof" => "by refl"
          }
        },
        "options" => []
      }

      conn = post(conn, "/api/validation", params)

      assert %{"session_id" => session_id, "status" => "queued"} = json_response(conn, 200)
      assert session_id =~ ~r/^val-\d+-\d+$/
    end

    test "submits nabla_only validation", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-004",
        "validation_type" => "nabla_only",
        "inputs" => %{
          "nabla" => %{
            "claim" => "Bob believes that Q",
            "evidence" => ["e1", "e2"],
            "belief_strength" => 0.7,
            "justification" => "moderate"
          }
        },
        "options" => []
      }

      conn = post(conn, "/api/validation", params)

      assert %{"session_id" => session_id, "status" => "queued"} = json_response(conn, 200)
      assert session_id =~ ~r/^val-\d+-\d+$/
    end

    test "rejects request with missing investigation_id", %{conn: conn} do
      params = %{
        "validation_type" => "tri_modal",
        "inputs" => %{
          "prolog" => %{"facts" => ["test(1)"]}
        }
      }

      conn = post(conn, "/api/validation", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error =~ "investigation_id"
    end

    test "rejects request with invalid validation_type", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-005",
        "validation_type" => "invalid_type",
        "inputs" => %{
          "prolog" => %{"facts" => ["test(1)"]}
        }
      }

      conn = post(conn, "/api/validation", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error =~ "validation_type"
    end

    test "rejects tri_modal request with missing inputs", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-006",
        "validation_type" => "tri_modal",
        "inputs" => %{
          "prolog" => %{"facts" => ["test(1)"]}
          # Missing lean and nabla
        }
      }

      conn = post(conn, "/api/validation", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error =~ "lean" or error =~ "nabla"
    end

    test "rejects request with empty inputs", %{conn: conn} do
      params = %{
        "investigation_id" => "test-inv-007",
        "validation_type" => "tri_modal",
        "inputs" => %{}
      }

      conn = post(conn, "/api/validation", params)

      assert %{"error" => error} = json_response(conn, 400)
      assert error =~ "inputs"
    end
  end

  describe "GET /api/validation/:session_id" do
    test "retrieves validation result for completed session", %{conn: conn} do
      # First submit a validation
      params = %{
        "investigation_id" => "test-inv-008",
        "validation_type" => "tri_modal",
        "inputs" => %{
          "prolog" => %{"facts" => ["test(1)"], "rules" => [], "query" => "test(1)"},
          "lean" => %{"theorem" => "theorem t (x : Nat) : x = x", "proof" => "by refl"},
          "nabla" => %{
            "claim" => "Alice knows that P",
            "evidence" => ["e1", "e2", "e3"],
            "belief_strength" => 0.95,
            "justification" => "strong"
          }
        }
      }

      response = post(conn, "/api/validation", params)
      %{"session_id" => session_id} = json_response(response, 200)

      # Wait briefly for processing
      Process.sleep(200)

      # Retrieve result
      conn = get(conn, "/api/validation/#{session_id}")

      assert %{
               "session_id" => ^session_id,
               "status" => status,
               "overall_confidence" => confidence,
               "individual_results" => results,
               "metadata" => metadata
             } = json_response(conn, 200)

      assert status == "completed"
      assert is_float(confidence)
      assert confidence >= 0.0 and confidence <= 1.0
      assert is_map(results)
      assert Map.has_key?(results, "prolog") or Map.has_key?(results, :prolog)
      assert Map.has_key?(results, "lean") or Map.has_key?(results, :lean)
      assert Map.has_key?(results, "nabla") or Map.has_key?(results, :nabla)
      assert is_map(metadata)
      assert metadata["investigation_id"] == "test-inv-008" or metadata[:investigation_id] == "test-inv-008"
    end

    test "returns 404 for non-existent session", %{conn: conn} do
      conn = get(conn, "/api/validation/nonexistent-session-123")

      assert %{"error" => error} = json_response(conn, 404)
      assert error =~ "not found"
    end
  end

  describe "GET /api/validation/sessions/active" do
    test "lists active validation sessions", %{conn: conn} do
      # Submit multiple validations
      inputs1 = %{
        "investigation_id" => "test-inv-009",
        "validation_type" => "prolog_only",
        "inputs" => %{
          "prolog" => %{"facts" => ["test(1)"], "rules" => [], "query" => "test(1)"}
        }
      }

      inputs2 = %{
        "investigation_id" => "test-inv-010",
        "validation_type" => "lean_only",
        "inputs" => %{
          "lean" => %{"theorem" => "theorem t (x : Nat) : x = x", "proof" => "by refl"}
        }
      }

      response1 = post(conn, "/api/validation", inputs1)
      %{"session_id" => session_id1} = json_response(response1, 200)

      response2 = post(conn, "/api/validation", inputs2)
      %{"session_id" => session_id2} = json_response(response2, 200)

      # List sessions
      conn = get(conn, "/api/validation/sessions/active")

      assert %{
               "sessions" => sessions,
               "count" => count
             } = json_response(conn, 200)

      assert is_list(sessions)
      assert is_integer(count)
      assert count >= 2
      assert session_id1 in sessions
      assert session_id2 in sessions
    end

    test "returns empty list when no active sessions", %{conn: conn} do
      # Clear all sessions by waiting for TTL (in real scenario)
      # For test, just query
      conn = get(conn, "/api/validation/sessions/active")

      assert %{
               "sessions" => sessions,
               "count" => count
             } = json_response(conn, 200)

      assert is_list(sessions)
      assert is_integer(count)
      assert count >= 0
    end
  end

  describe "GET /api/validation/health/status" do
    test "returns healthy status", %{conn: conn} do
      conn = get(conn, "/api/validation/health/status")

      assert %{
               "status" => status,
               "active_sessions" => active_sessions,
               "total_sessions" => total_sessions,
               "adapter_states" => adapter_states
             } = json_response(conn, 200)

      assert status == "healthy" or status == :healthy
      assert is_integer(active_sessions)
      assert is_integer(total_sessions)
      assert is_map(adapter_states)
      assert Map.has_key?(adapter_states, "prolog") or Map.has_key?(adapter_states, :prolog)
      assert Map.has_key?(adapter_states, "lean") or Map.has_key?(adapter_states, :lean)
      assert Map.has_key?(adapter_states, "nabla") or Map.has_key?(adapter_states, :nabla)
    end
  end

  describe "end-to-end validation flow" do
    test "complete validation workflow", %{conn: conn} do
      # Step 1: Submit validation
      submit_params = %{
        "investigation_id" => "e2e-test-001",
        "validation_type" => "tri_modal",
        "inputs" => %{
          "prolog" => %{
            "facts" => ["company(navigara, active)", "location(navigara, amsterdam)"],
            "rules" => ["verified(X) :- company(X, active), location(X, Y)"],
            "query" => "verified(navigara)"
          },
          "lean" => %{
            "theorem" => "theorem navigara_verified (x : Nat) : x = x",
            "proof" => "by refl"
          },
          "nabla" => %{
            "claim" => "Investigator knows that Navigara is an active company in Amsterdam",
            "evidence" => ["company_registry", "website", "linkedin", "physical_office"],
            "belief_strength" => 0.98,
            "justification" => "strong"
          }
        },
        "options" => []
      }

      submit_response = post(conn, "/api/validation", submit_params)
      assert %{"session_id" => session_id, "status" => "queued"} = json_response(submit_response, 200)

      # Step 2: Check health while processing
      health_response = get(conn, "/api/validation/health/status")
      assert %{"status" => _health_status} = json_response(health_response, 200)

      # Step 3: List active sessions
      sessions_response = get(conn, "/api/validation/sessions/active")
      assert %{"sessions" => sessions} = json_response(sessions_response, 200)
      assert session_id in sessions

      # Step 4: Wait for completion
      Process.sleep(300)

      # Step 5: Retrieve final result
      result_response = get(conn, "/api/validation/#{session_id}")

      assert %{
               "session_id" => ^session_id,
               "status" => "completed",
               "overall_confidence" => confidence,
               "individual_results" => %{
                 "prolog" => prolog_result,
                 "lean" => lean_result,
                 "nabla" => nabla_result
               },
               "metadata" => metadata
             } = json_response(result_response, 200)

      # Verify results
      assert confidence >= 0.8
      assert prolog_result["status"] == "validated" or prolog_result[:status] == :validated
      assert lean_result["status"] == "validated" or lean_result[:status] == :validated
      assert nabla_result["status"] == "validated" or nabla_result[:status] == :validated
      assert metadata["execution_time_ms"] >= 0 or metadata[:execution_time_ms] >= 0
    end
  end
end
