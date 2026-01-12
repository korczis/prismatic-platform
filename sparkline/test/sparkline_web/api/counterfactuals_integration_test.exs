defmodule SparklineWeb.Api.CounterfactualsIntegrationTest do
  @moduledoc """
  Integration test for enhanced counterfactual exposure in API responses.
  Tests that the API properly exposes all counterfactual scenarios.

  NOTE: This test requires API authentication to be properly configured.
  If running in a test environment without API keys, consider mocking
  the authentication layer or using a test-specific API key.
  """
  use SparklineWeb.ConnCase, async: true

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  setup do
    # Create test user and workspace
    user = create_user()
    workspace = create_workspace(%{owner_id: user.id})

    # Generate a test API key for the workspace
    {:ok, api_key} =
      Sparkline.ApiKeys.create_api_key(workspace.id, %{
        name: "Test API Key",
        scopes: ["analyze:create", "analyze:read"]
      })

    %{user: user, workspace: workspace, api_key: api_key}
  end

  describe "API counterfactual exposure" do
    test "POST /api/sparkline/v1/analyze exposes all counterfactuals", %{
      conn: conn,
      api_key: api_key
    } do
      # Content designed to generate multiple counterfactuals
      request_body = %{
        "content" => "Check out our new product launch today",
        "platform" => "x",
        "timing" => "now"
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      assert response = json_response(conn, 200)

      # Verify backward compatibility - counterfactuals field exists and is an array
      assert Map.has_key?(response, "counterfactuals")
      assert is_list(response["counterfactuals"])
      assert length(response["counterfactuals"]) <= 3

      # Verify new field - counterfactuals_all exists and is an array
      assert Map.has_key?(response, "counterfactuals_all")
      assert is_list(response["counterfactuals_all"])

      # Verify meta contains counterfactuals_total
      assert Map.has_key?(response["meta"], "counterfactuals_total")
      assert is_integer(response["meta"]["counterfactuals_total"])

      # Verify consistency between fields
      total = response["meta"]["counterfactuals_total"]
      assert length(response["counterfactuals_all"]) == total

      # If more than 3 counterfactuals, verify truncation
      if total > 3 do
        assert length(response["counterfactuals"]) == 3
        # Verify counterfactuals is top 3 from counterfactuals_all
        top_3 = Enum.take(response["counterfactuals_all"], 3)
        assert response["counterfactuals"] == top_3
      else
        # When 3 or fewer, both fields should be identical
        assert response["counterfactuals"] == response["counterfactuals_all"]
      end

      # Verify structure of counterfactual items
      if total > 0 do
        first_counterfactual = List.first(response["counterfactuals_all"])
        assert Map.has_key?(first_counterfactual, "change")
        assert Map.has_key?(first_counterfactual, "delta")
        assert Map.has_key?(first_counterfactual, "explanation")
        assert Map.has_key?(first_counterfactual, "confidence")
      end
    end

    test "handles edge case with no counterfactuals gracefully", %{conn: conn, api_key: api_key} do
      # Very simple content that might not generate counterfactuals
      request_body = %{
        "content" => "Hi",
        "platform" => "x"
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      assert response = json_response(conn, 200)

      # All fields should exist even with no/few counterfactuals
      assert Map.has_key?(response, "counterfactuals")
      assert Map.has_key?(response, "counterfactuals_all")
      assert Map.has_key?(response["meta"], "counterfactuals_total")

      # Fields should be consistent
      assert is_list(response["counterfactuals"])
      assert is_list(response["counterfactuals_all"])
      assert length(response["counterfactuals_all"]) == response["meta"]["counterfactuals_total"]

      # With simple content, both arrays should be identical
      assert response["counterfactuals"] == Enum.take(response["counterfactuals_all"], 3)
    end
  end
end
