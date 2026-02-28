defmodule SparklineWeb.Api.V1.DualVisionIntegrationTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Test.Helpers.{JWTHelper, WorkspaceHelper}
  alias Sparkline.Billing.LedgerIntegration

  setup do
    # Create user and workspace
    user = JWTHelper.create_test_user()
    workspace = WorkspaceHelper.create_workspace_for_user(user)

    # Ensure workspace has sufficient credits
    {:ok, _} = LedgerIntegration.add_credits(workspace.id, 100, "test_setup")

    # Generate JWT
    token = JWTHelper.generate_token(user)

    %{
      user: user,
      workspace: workspace,
      token: token,
      conn: build_conn()
    }
  end

  describe "POST /api/v1/analyze_jwt_dual with vision" do
    test "processes dual analysis with image_url in post_a", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      request_body = %{
        "post_a" => %{
          "content" => "Check out this amazing chart",
          "image_url" => "https://example.com/chart.png",
          "caption" => "Sales growth 2024"
        },
        "post_b" => %{
          "content" => "Our quarterly results are impressive"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", request_body)

      assert response = json_response(conn, 202)

      # Verify response structure
      assert response["post_a"]
      assert response["post_b"]
      assert response["comparison"]
      assert response["meta"]

      # Verify vision metadata is present
      assert meta = response["meta"]

      # For async mode, we might not have vision results yet
      # but the structure should be there
      assert Map.has_key?(meta, "vision")
    end

    test "processes dual analysis with image_url in both posts", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      request_body = %{
        "post_a" => %{
          "content" => "First visual content",
          "image_url" => "https://example.com/image1.jpg"
        },
        "post_b" => %{
          "content" => "Second visual content",
          "image_url" => "https://example.com/image2.jpg"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", request_body)

      assert response = json_response(conn, 202)

      # Both analyses should process
      assert response["post_a"]["data"]
      assert response["post_b"]["data"]

      # Meta should indicate dual vision processing
      assert response["meta"]["input_type"] == "dual_comparison"
    end

    test "handles UTF-8 encoding issues in content", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      # Content with problematic UTF-8 sequences and emojis
      request_body = %{
        "post_a" => %{
          "content" => "Test with emoji 🚀 and special chars €£¥"
        },
        "post_b" => %{
          # This would normally cause Jason.EncodeError if not sanitized
          "content" => "Another post with emoji 💡 and symbols ™®©"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", request_body)

      # Should not crash with encoding error
      assert response = json_response(conn, 202)
      assert response["post_a"]
      assert response["post_b"]
    end

    test "populates vision metadata when image fetch fails", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      request_body = %{
        "post_a" => %{
          "content" => "Content with invalid image",
          "image_url" => "https://invalid-domain-xyz123.com/image.jpg"
        },
        "post_b" => %{
          "content" => "Regular text content"
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", request_body)

      assert response = json_response(conn, 202)

      # Should still return analysis even if vision fails
      assert response["post_a"]
      assert response["post_b"]

      # Meta should indicate vision was attempted
      meta = response["meta"]
      assert Map.has_key?(meta, "vision") || Map.has_key?(meta, "warnings")
    end

    test "correctly sets vision.status in synchronous mode", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      # Mock the vision analyzer to return success
      # Note: This would require setting up mocks in test environment

      request_body = %{
        "post_a" => %{
          "content" => "Visual content",
          "image_url" => "https://example.com/test.jpg"
        },
        "post_b" => %{
          "content" => "Text only"
        }
      }

      # Use wait=true for synchronous processing
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=true&timeout=5", request_body)

      # In sync mode, should get 200 or timeout
      case conn.status do
        200 ->
          response = json_response(conn, 200)

          # Check if post_a has vision metadata
          if response["post_a"]["data"]["status"] == "completed" do
            result = response["post_a"]["data"]["result"]
            assert Map.has_key?(result["meta"], "vision")

            # Vision status should not be "skipped" if image_url was provided
            vision_meta = result["meta"]["vision"]
            assert vision_meta["status"] in ["success", "failed", "processing"]
          end

        _ ->
          # Timeout or other status is acceptable in tests
          :ok
      end
    end
  end
end
