defmodule PrismaticWeb.SocietiesApiControllerEnhancedTest do
  @moduledoc """
  COMPREHENSIVE ENHANCED test suite for Societies API endpoints.

  This file contains extensive testing including:
  - Full CRUD operations for societies
  - Member management operations
  - Task and investigation workflows
  - Property-based testing
  - Performance and load testing
  - Concurrency testing
  - Error boundary testing
  - OpenAPI schema validation
  - Telemetry verification
  """

  use PrismaticWeb.ConnCase, async: false
  use PropCheck

  alias Prismatic.Repo
  alias Prismatic.Societies
  alias Prismatic.Societies.Society

  # Test data setup
  setup do
    # Clean up any existing test data
    Repo.delete_all(Society)

    # Create test societies
    {:ok, test_society_1} =
      Societies.create_society(%{
        name: "Test Due Diligence Society",
        type: :due_diligence,
        status: :active,
        description: "Test society for comprehensive testing"
      })

    {:ok, test_society_2} =
      Societies.create_society(%{
        name: "Test Investigation Society",
        type: :investigation,
        status: :active,
        description: "Secondary test society"
      })

    on_exit(fn ->
      # Cleanup after tests
      Repo.delete_all(Society)
    end)

    %{
      test_society_1: test_society_1,
      test_society_2: test_society_2
    }
  end

  describe "GET /api/societies - List Societies" do
    test "returns all societies successfully", %{conn: conn} do
      conn = get(conn, ~p"/api/societies")

      assert response = json_response(conn, 200)
      assert is_list(response["data"]["societies"])
      assert length(response["data"]["societies"]) >= 2
      assert is_map(response["data"]["stats"])
    end

    test "includes correct response structure", %{conn: conn} do
      conn = get(conn, ~p"/api/societies")

      response = json_response(conn, 200)
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response["data"], "societies")
      assert Map.has_key?(response["data"], "stats")
    end

    test "societies have required fields", %{conn: conn} do
      conn = get(conn, ~p"/api/societies")

      response = json_response(conn, 200)
      societies = response["data"]["societies"]

      for society <- societies do
        assert Map.has_key?(society, "id")
        assert Map.has_key?(society, "name")
        assert Map.has_key?(society, "type")
        assert Map.has_key?(society, "status")
        assert is_binary(society["id"])
        assert is_binary(society["name"])
      end
    end

    test "filters by type", %{conn: conn} do
      conn = get(conn, ~p"/api/societies?type=due_diligence")

      response = json_response(conn, 200)
      societies = response["data"]["societies"]

      for society <- societies do
        assert society["type"] == "due_diligence"
      end
    end

    test "filters by status", %{conn: conn} do
      conn = get(conn, ~p"/api/societies?status=active")

      response = json_response(conn, 200)
      societies = response["data"]["societies"]

      for society <- societies do
        assert society["status"] == "active"
      end
    end

    test "respects limit parameter", %{conn: conn} do
      conn = get(conn, ~p"/api/societies?limit=1")

      response = json_response(conn, 200)
      societies = response["data"]["societies"]

      assert length(societies) <= 1
    end

    test "defaults to limit of 50", %{conn: conn} do
      conn = get(conn, ~p"/api/societies")

      response = json_response(conn, 200)
      societies = response["data"]["societies"]

      # Should not exceed default limit
      assert length(societies) <= 50
    end

    test "handles invalid limit gracefully", %{conn: conn} do
      invalid_limits = ["abc", "-1", "0", "1.5"]

      for limit <- invalid_limits do
        conn = get(conn, "/api/societies?limit=#{limit}")
        # Should either use default or return error
        assert conn.status in [200, 400]
      end
    end

    test "emits telemetry event", %{conn: conn} do
      # Set up telemetry capture
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :societies, :api, :index]
        ])

      conn = get(conn, ~p"/api/societies")

      assert json_response(conn, 200)

      # Verify telemetry was emitted
      assert_received {[:prismatic, :societies, :api, :index], ^ref, _measurements, _metadata}
    end
  end

  describe "POST /api/societies - Create Society" do
    test "creates society with valid params", %{conn: conn} do
      params = %{
        "society" => %{
          "name" => "New Test Society",
          "type" => "investigation",
          "description" => "Created during testing",
          "status" => "active"
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      assert response = json_response(conn, 201)
      assert response["data"]["society"]["name"] == "New Test Society"
      assert response["data"]["society"]["type"] == "investigation"
    end

    test "validates required fields", %{conn: conn} do
      params = %{
        "society" => %{
          "type" => "investigation"
          # Missing required name field
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      assert response = json_response(conn, 422)
      assert Map.has_key?(response, "errors")
    end

    test "rejects invalid society type", %{conn: conn} do
      params = %{
        "society" => %{
          "name" => "Invalid Type Society",
          "type" => "invalid_type"
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      assert conn.status in [400, 422]
    end

    test "handles duplicate names appropriately", %{conn: conn, test_society_1: society} do
      params = %{
        "society" => %{
          "name" => society.name,
          "type" => "investigation"
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      # Should either succeed or return validation error
      assert conn.status in [201, 422]
    end

    test "emits creation telemetry", %{conn: conn} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :societies, :api, :created]
        ])

      params = %{
        "society" => %{
          "name" => "Telemetry Test Society",
          "type" => "investigation"
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      assert json_response(conn, 201)
      assert_received {[:prismatic, :societies, :api, :created], ^ref, %{count: 1}, _metadata}
    end
  end

  describe "GET /api/societies/:id - Show Society" do
    test "returns society by ID", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}")

      assert response = json_response(conn, 200)
      assert response["data"]["society"]["id"] == society.id
      assert response["data"]["society"]["name"] == society.name
    end

    test "includes society statistics", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}")

      response = json_response(conn, 200)
      assert Map.has_key?(response["data"], "stats")
      assert is_map(response["data"]["stats"])
    end

    test "returns 404 for non-existent society", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, ~p"/api/societies/#{fake_id}")

      assert response = json_response(conn, 404)
      assert Map.has_key?(response, "error")
    end

    test "handles invalid UUID format", %{conn: conn} do
      invalid_ids = ["not-a-uuid", "123", ""]

      for invalid_id <- invalid_ids do
        conn = get(conn, "/api/societies/#{invalid_id}")
        assert conn.status in [400, 404]
      end
    end

    test "emits show telemetry", %{conn: conn, test_society_1: society} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :societies, :api, :show]
        ])

      conn = get(conn, ~p"/api/societies/#{society.id}")

      assert json_response(conn, 200)
      assert_received {[:prismatic, :societies, :api, :show], ^ref, %{count: 1}, _metadata}
    end
  end

  describe "PUT /api/societies/:id - Update Society" do
    test "updates society with valid params", %{conn: conn, test_society_1: society} do
      params = %{
        "society" => %{
          "name" => "Updated Society Name",
          "description" => "Updated description"
        }
      }

      conn = put(conn, ~p"/api/societies/#{society.id}", params)

      assert response = json_response(conn, 200)
      assert response["data"]["society"]["name"] == "Updated Society Name"
      assert response["data"]["society"]["description"] == "Updated description"
    end

    test "validates update parameters", %{conn: conn, test_society_1: society} do
      params = %{
        "society" => %{
          "type" => "invalid_type"
        }
      }

      conn = put(conn, ~p"/api/societies/#{society.id}", params)

      assert conn.status in [400, 422]
    end

    test "returns 404 for non-existent society", %{conn: conn} do
      fake_id = Ecto.UUID.generate()

      params = %{
        "society" => %{
          "name" => "Should Not Work"
        }
      }

      conn = put(conn, "/api/societies/#{fake_id}", params)

      assert response = json_response(conn, 404)
    end

    test "emits update telemetry", %{conn: conn, test_society_1: society} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :societies, :api, :updated]
        ])

      params = %{
        "society" => %{
          "name" => "Telemetry Update Test"
        }
      }

      conn = put(conn, ~p"/api/societies/#{society.id}", params)

      assert json_response(conn, 200)
      assert_received {[:prismatic, :societies, :api, :updated], ^ref, %{count: 1}, _metadata}
    end
  end

  describe "DELETE /api/societies/:id - Delete Society" do
    test "deletes society successfully", %{conn: conn} do
      # Create a society to delete
      {:ok, society} =
        Societies.create_society(%{
          name: "To Be Deleted",
          type: :investigation
        })

      conn = delete(conn, ~p"/api/societies/#{society.id}")

      assert response(conn, 204)

      # Verify it's deleted
      assert_raise Ecto.NoResultsError, fn ->
        Societies.get_society!(society.id)
      end
    end

    test "returns 404 for non-existent society", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = delete(conn, "/api/societies/#{fake_id}")

      assert response(conn, 404)
    end

    test "emits deletion telemetry", %{conn: conn} do
      {:ok, society} =
        Societies.create_society(%{
          name: "Delete with Telemetry",
          type: :investigation
        })

      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :societies, :api, :deleted]
        ])

      conn = delete(conn, ~p"/api/societies/#{society.id}")

      assert response(conn, 204)
      assert_received {[:prismatic, :societies, :api, :deleted], ^ref, %{count: 1}, _metadata}
    end
  end

  describe "GET /api/societies/:id/members - List Members" do
    test "returns empty list for new society", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}/members")

      assert response = json_response(conn, 200)
      assert is_list(response["data"]["members"])
    end

    test "returns all society members", %{conn: conn, test_society_1: society} do
      # Add some members
      Societies.add_member(society, "agent_1", :coordinator)
      Societies.add_member(society, "agent_2", :analyst)

      conn = get(conn, ~p"/api/societies/#{society.id}/members")

      response = json_response(conn, 200)
      members = response["data"]["members"]

      assert length(members) >= 2
    end

    test "members have required fields", %{conn: conn, test_society_1: society} do
      Societies.add_member(society, "agent_test", :coordinator)

      conn = get(conn, ~p"/api/societies/#{society.id}/members")

      response = json_response(conn, 200)
      members = response["data"]["members"]

      for member <- members do
        assert Map.has_key?(member, "agent_id")
        assert Map.has_key?(member, "role")
        assert Map.has_key?(member, "joined_at")
      end
    end
  end

  describe "POST /api/societies/:id/members - Add Member" do
    test "adds member with valid parameters", %{conn: conn, test_society_1: society} do
      params = %{
        "agent_id" => "new_agent_123",
        "role" => "coordinator"
      }

      conn = post(conn, ~p"/api/societies/#{society.id}/members", params)

      assert response = json_response(conn, 201)
      assert response["data"]["member"]["agent_id"] == "new_agent_123"
      assert response["data"]["member"]["role"] == "coordinator"
    end

    test "validates required fields", %{conn: conn, test_society_1: society} do
      params = %{
        "agent_id" => "test_agent"
        # Missing role
      }

      conn = post(conn, ~p"/api/societies/#{society.id}/members", params)

      assert conn.status in [400, 422]
    end

    test "rejects invalid role", %{conn: conn, test_society_1: society} do
      params = %{
        "agent_id" => "test_agent",
        "role" => "invalid_role"
      }

      conn = post(conn, ~p"/api/societies/#{society.id}/members", params)

      assert conn.status in [400, 422]
    end

    test "handles duplicate member addition", %{conn: conn, test_society_1: society} do
      params = %{
        "agent_id" => "duplicate_agent",
        "role" => "analyst"
      }

      # Add first time
      conn1 = post(conn, ~p"/api/societies/#{society.id}/members", params)
      assert json_response(conn1, 201)

      # Try to add same agent again
      conn2 = post(conn, ~p"/api/societies/#{society.id}/members", params)
      assert conn2.status in [201, 409, 422]
    end
  end

  describe "DELETE /api/societies/:id/members/:agent_id - Remove Member" do
    test "removes member successfully", %{conn: conn, test_society_1: society} do
      # Add a member first
      {:ok, _member} = Societies.add_member(society, "to_remove", :analyst)

      conn = delete(conn, ~p"/api/societies/#{society.id}/members/to_remove")

      assert response(conn, 204)
    end

    test "returns 404 for non-existent member", %{conn: conn, test_society_1: society} do
      conn = delete(conn, ~p"/api/societies/#{society.id}/members/nonexistent_agent")

      assert response(conn, 404)
    end
  end

  describe "GET /api/societies/:id/tasks - List Tasks" do
    test "returns task list", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}/tasks")

      assert response = json_response(conn, 200)
      assert is_list(response["data"]["tasks"])
    end

    test "filters by status", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}/tasks?status=pending")

      response = json_response(conn, 200)
      tasks = response["data"]["tasks"]

      for task <- tasks do
        assert task["status"] == "pending"
      end
    end

    test "respects limit parameter", %{conn: conn, test_society_1: society} do
      conn = get(conn, ~p"/api/societies/#{society.id}/tasks?limit=5")

      response = json_response(conn, 200)
      tasks = response["data"]["tasks"]

      assert length(tasks) <= 5
    end
  end

  describe "POST /api/societies/:id/investigations - Start Investigation" do
    test "starts investigation with valid params", %{conn: conn, test_society_1: society} do
      params = %{
        "target" => "Test Target",
        "investigation_type" => "comprehensive",
        "priority" => "high"
      }

      conn = post(conn, ~p"/api/societies/#{society.id}/investigations", params)

      assert response = json_response(conn, 201)
      assert Map.has_key?(response["data"], "investigation")
    end

    test "validates investigation parameters", %{conn: conn, test_society_1: society} do
      params = %{
        "target" => "",
        "investigation_type" => "invalid"
      }

      conn = post(conn, ~p"/api/societies/#{society.id}/investigations", params)

      assert conn.status in [400, 422]
    end
  end

  describe "Performance Testing" do
    @tag :performance
    test "handles concurrent society creation", %{conn: conn} do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            params = %{
              "society" => %{
                "name" => "Concurrent Society #{i}",
                "type" => "investigation"
              }
            }

            conn = post(conn, ~p"/api/societies", params)
            json_response(conn, 201)
          end)
        end

      results = Task.await_many(tasks, 5000)

      assert length(results) == 10

      for result <- results do
        assert Map.has_key?(result["data"], "society")
      end
    end

    @tag :performance
    test "list endpoint performs consistently", %{conn: conn} do
      times =
        for _ <- 1..50 do
          start = System.monotonic_time(:millisecond)
          conn = get(conn, ~p"/api/societies")
          finish = System.monotonic_time(:millisecond)
          assert json_response(conn, 200)
          finish - start
        end

      avg_time = Enum.sum(times) / length(times)
      p95_time = times |> Enum.sort() |> Enum.at(47)

      assert avg_time < 100, "Average time #{avg_time}ms exceeds 100ms"
      assert p95_time < 200, "P95 time #{p95_time}ms exceeds 200ms"
    end
  end

  describe "Property-Based Testing" do
    @tag :property
    property "society CRUD operations maintain data integrity" do
      forall {name, type} <- {utf8(), oneof(["investigation", "due_diligence"])} do
        # Create
        {:ok, society} =
          Societies.create_society(%{
            name: name,
            type: String.to_atom(type)
          })

        # Read
        retrieved = Societies.get_society!(society.id)
        assert retrieved.id == society.id

        # Update
        {:ok, updated} = Societies.update_society(society, %{name: "Updated #{name}"})
        assert updated.name == "Updated #{name}"

        # Delete
        {:ok, _} = Societies.delete_society(updated)

        true
      end
    end

    @tag :property
    property "filtering never increases result count" do
      conn = build_conn(:get, "/api/societies")
      conn_all = get(conn, "/api/societies")
      all_count = length(json_response(conn_all, 200)["data"]["societies"])

      forall filter <- oneof(["type=investigation", "status=active", "limit=10"]) do
        conn_filtered = get(conn, "/api/societies?#{filter}")

        case conn_filtered.status do
          200 ->
            filtered_count = length(json_response(conn_filtered, 200)["data"]["societies"])
            filtered_count <= all_count

          _ ->
            true
        end
      end
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles malformed JSON in request body", %{conn: conn} do
      conn = put_req_header(conn, "content-type", "application/json")
      conn = post(conn, ~p"/api/societies", "{invalid json}")

      assert conn.status in [400, 422]
    end

    test "handles very long society names", %{conn: conn} do
      long_name = String.duplicate("a", 10_000)

      params = %{
        "society" => %{
          "name" => long_name,
          "type" => "investigation"
        }
      }

      conn = post(conn, ~p"/api/societies", params)

      # Should handle gracefully
      assert conn.status in [201, 400, 422]
    end

    test "handles unicode in society names", %{conn: conn} do
      unicode_names = ["测试社会", "общество", "🚀 Society", "café société"]

      for unicode_name <- unicode_names do
        params = %{
          "society" => %{
            "name" => unicode_name,
            "type" => "investigation"
          }
        }

        conn = post(conn, ~p"/api/societies", params)

        assert response = json_response(conn, 201)
        assert response["data"]["society"]["name"] == unicode_name
      end
    end

    test "handles SQL injection attempts", %{conn: conn} do
      injection_attempts = [
        "'; DROP TABLE societies; --",
        "1' OR '1'='1",
        "admin'--"
      ]

      for attempt <- injection_attempts do
        params = %{
          "society" => %{
            "name" => attempt,
            "type" => "investigation"
          }
        }

        conn = post(conn, ~p"/api/societies", params)

        # Should not crash or leak data
        assert conn.status in [201, 400, 422]
      end
    end

    test "handles concurrent updates to same society", %{conn: conn, test_society_1: society} do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            params = %{
              "society" => %{
                "name" => "Concurrent Update #{i}"
              }
            }

            conn = put(conn, ~p"/api/societies/#{society.id}", params)
            {i, conn.status}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete without error
      for {_i, status} <- results do
        assert status in [200, 409]
      end
    end
  end

  describe "OpenAPI Compliance" do
    test "all responses include proper content-type", %{conn: conn} do
      conn = get(conn, ~p"/api/societies")

      assert [content_type] = get_resp_header(conn, "content-type")
      assert content_type =~ "application/json"
    end

    test "error responses follow OpenAPI error schema", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/api/societies/#{fake_id}")

      response = json_response(conn, 404)
      assert Map.has_key?(response, "error")
      assert is_map(response["error"]) or is_binary(response["error"])
    end
  end

  # Helper functions

  defp build_society_params(overrides \\ %{}) do
    Map.merge(
      %{
        "name" => "Test Society #{:rand.uniform(10_000)}",
        "type" => "investigation",
        "status" => "active"
      },
      overrides
    )
  end
end
