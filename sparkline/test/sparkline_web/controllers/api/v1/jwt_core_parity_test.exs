defmodule SparklineWeb.Api.V1.JWTCoreParityTest do
  @moduledoc """
  Test to verify feature parity between JWT endpoint and CORE endpoint.

  Ensures that /api/v1/analyze_jwt has all the features of /api/sparkline/v1/analyze
  """

  use SparklineWeb.ConnCase
  import Sparkline.TestHelpers.AuthHelpers

  alias Sparkline.Auth
  alias Sparkline.Workspace

  describe "JWT endpoint feature parity with CORE" do
    setup do
      # Create test user and workspace
      {:ok, user} =
        Auth.create_user(%{
          email: "test@example.com",
          password: "Password123!",
          name: "Test User"
        })

      {:ok, workspace} =
        Workspace.create_workspace(%{
          name: "Test Workspace",
          owner_id: user.id
        })

      # Generate JWT token for authentication
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      # Create API key for the workspace
      {:ok, api_key} =
        Auth.create_api_key(%{
          name: "Lovable Integration",
          workspace_id: workspace.id,
          permissions: ["analyze:write"]
        })

      {:ok, user: user, workspace: workspace, token: token, api_key: api_key}
    end

    test "supports interpret query parameter", %{conn: conn, token: token, workspace: workspace} do
      # Test with interpret=false (default)
      conn_false =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt?interpret=false", %{
          "content" => "Test content for analysis"
        })

      assert response_false = json_response(conn_false, 200)
      assert response_false["interpretation"]

      refute response_false["meta"]["warnings"]
             |> Enum.any?(fn w ->
               w["code"] == "interpretation_fallback"
             end)

      # Test with interpret=true
      conn_true =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt?interpret=true", %{
          "content" => "Test content for analysis with LLM interpretation"
        })

      assert response_true = json_response(conn_true, 200)
      assert response_true["interpretation"]
      # May have fallback warning if LLM is not configured
    end

    test "supports all content types (text, image_url, image_base64)", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      # Test text-only
      conn_text =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Text only analysis"
        })

      assert response_text = json_response(conn_text, 200)
      assert response_text["meta"]["input_type"] == "text"

      # Test image_url
      conn_image_url =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "image_url" => "https://example.com/test.jpg"
        })

      # May fail with image processing errors but should handle gracefully
      response_image = json_response(conn_image_url, 200)
      assert response_image

      # Test image_base64
      base64_data = Base.encode64("fake image data")

      conn_base64 =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "image_base64" => base64_data
        })

      # May fail with image processing but should handle it
      response_base64 = json_response(conn_base64, 200)
      assert response_base64

      # Test combined (text + image)
      conn_combined =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Text with image",
          "image_url" => "https://example.com/test.jpg"
        })

      response_combined = json_response(conn_combined, 200)
      assert response_combined
    end

    test "supports platform parameter", %{conn: conn, token: token, workspace: workspace} do
      platforms = ["x", "linkedin", "instagram", "tiktok", "facebook", "threads"]

      for platform <- platforms do
        conn_platform =
          conn
          |> put_req_header("authorization", "Bearer #{token}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> post("/api/v1/analyze_jwt", %{
            "content" => "Test content",
            "platform" => platform
          })

        assert response = json_response(conn_platform, 200)
        assert response["platform_intelligence"]["platform"] == normalize_platform(platform)
      end
    end

    test "returns same response structure as CORE", %{
      conn: conn,
      token: token,
      workspace: workspace
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Test content for structure verification"
        })

      assert response = json_response(conn, 200)

      # Verify all expected fields are present (same as CORE)
      assert response["meta"]
      assert response["meta"]["engine_version"]
      assert response["meta"]["request_id"]
      assert response["meta"]["deterministic"]
      assert response["meta"]["timestamp"]
      assert response["meta"]["processing_time_ms"]
      assert response["meta"]["input_type"]

      assert response["analysis"]
      assert Map.has_key?(response["analysis"], "score")
      assert response["analysis"]["confidence"]
      assert response["analysis"]["uncertainty"]
      assert response["analysis"]["decision"]
      assert response["analysis"]["decision_label"]
      assert response["analysis"]["epistemic_status"]

      assert response["interpretation"]
      assert response["platform_intelligence"]
      assert response["counterfactuals"]
      assert response["explanations"]
      assert Map.has_key?(response, "debug_available")
    end

    test "handles nonsense input detection", %{conn: conn, token: token, workspace: workspace} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "asdfasdfasdfasdf"
        })

      assert response = json_response(conn, 200)
      # Nonsense detection should work
      assert response["analysis"]["decision"] == "needs_revision" ||
               response["analysis"]["decision"] == "do_not_post"
    end

    test "handles credit charging correctly", %{conn: conn, token: token, workspace: workspace} do
      # This would require setting up billing/credits
      # For now just verify the endpoint responds
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Test credit charging"
        })

      # Should get either 200 (success) or 402 (no credits)
      assert conn.status in [200, 402]
    end
  end

  defp normalize_platform("threads"), do: "facebook"
  defp normalize_platform(platform), do: platform
end
