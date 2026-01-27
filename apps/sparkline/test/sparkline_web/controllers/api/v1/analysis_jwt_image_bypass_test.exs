defmodule SparklineWeb.Controllers.Api.V1.AnalysisJwtImageBypassTest do
  @moduledoc """
  Controller-level tests for JWT analyze endpoint with image+empty content bypass.

  These tests ensure that POST /api/v1/analyze_jwt with image_url and empty/placeholder content
  does NOT return guidance_provided/needs_more_context responses.
  """
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.{Accounts, Workspaces}

  setup %{conn: conn} do
    # Create a test user and workspace
    {:ok, user} =
      Accounts.create_user(%{
        email: "test@example.com",
        password: "Test123!",
        first_name: "Test",
        last_name: "User"
      })

    {:ok, workspace} =
      Workspaces.create_workspace(%{
        name: "Test Workspace",
        user_id: user.id
      })

    # Generate JWT token for authentication
    {:ok, token, _claims} = SparklineWeb.Auth.Guardian.encode_and_sign(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    %{conn: conn, user: user, workspace: workspace, token: token}
  end

  describe "POST /api/v1/analyze_jwt - image with empty content bypass" do
    test "image_url only (no content field) - should NOT return guidance_provided", %{conn: conn} do
      params = %{
        "image_url" => "https://example.com/test-image.png"
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should NOT be guidance response
      refute get_in(response, ["analysis", "status"]) == "guidance_provided"
      refute get_in(response, ["analysis", "decision"]) == "needs_more_context"

      # Should proceed to actual analysis (or at least past the validity gate)
      # The exact response depends on downstream vision processing, but it should not be blocked at validation
      assert is_map(response["meta"])

      # If it reaches vision processing, it might return different responses,
      # but the key is that it's NOT blocked by validity gate with guidance
    end

    test "image_url with empty content string - should NOT return guidance_provided", %{
      conn: conn
    } do
      params = %{
        "image_url" => "https://example.com/test-image.png",
        "content" => ""
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should NOT be guidance response
      refute get_in(response, ["analysis", "status"]) == "guidance_provided"
      refute get_in(response, ["analysis", "decision"]) == "needs_more_context"

      # Should have proceeded past validity gate
      assert is_map(response["meta"])
    end

    test "image_url with placeholder content - should NOT return guidance_provided", %{conn: conn} do
      params = %{
        "image_url" => "https://example.com/test-image.png",
        "content" => "[Image-only content]"
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should NOT be guidance response
      refute get_in(response, ["analysis", "status"]) == "guidance_provided"
      refute get_in(response, ["analysis", "decision"]) == "needs_more_context"

      # Should have proceeded past validity gate
      assert is_map(response["meta"])
    end

    test "image_url with whitespace content - should NOT return guidance_provided", %{conn: conn} do
      params = %{
        "image_url" => "https://example.com/test-image.png",
        "content" => "   "
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should NOT be guidance response
      refute get_in(response, ["analysis", "status"]) == "guidance_provided"
      refute get_in(response, ["analysis", "decision"]) == "needs_more_context"

      # Should have proceeded past validity gate
      assert is_map(response["meta"])
    end
  end

  describe "POST /api/v1/analyze_jwt - normal validation preserved" do
    test "no image with empty content - should still return guidance_provided (normal behavior)",
         %{conn: conn} do
      params = %{
        "content" => ""
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should still get guidance for text-only empty content (normal behavior preserved)
      assert get_in(response, ["analysis", "status"]) == "guidance_provided"
      assert get_in(response, ["analysis", "decision"]) == "needs_more_context"
      assert get_in(response, ["meta", "credits_charged"]) == false
    end

    test "image_url with substantial content - should proceed normally (not bypass)", %{
      conn: conn
    } do
      params = %{
        "image_url" => "https://example.com/test-image.png",
        "content" => "Please analyze this image for viral potential on Instagram"
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should proceed normally (not bypass) since content is substantial
      # The exact response depends on downstream processing, but should not be guidance
      refute get_in(response, ["analysis", "status"]) == "guidance_provided"
      assert is_map(response["meta"])
    end
  end

  describe "error cases" do
    test "empty image_url does not trigger bypass", %{conn: conn} do
      params = %{
        "image_url" => "",
        "content" => ""
      }

      response =
        conn
        |> post("/api/v1/analyze_jwt", params)
        |> json_response(200)

      # Should get guidance because image_url is empty (no bypass)
      assert get_in(response, ["analysis", "status"]) == "guidance_provided"
      assert get_in(response, ["analysis", "decision"]) == "needs_more_context"
    end
  end
end
