defmodule SparklineWeb.Api.V1.CanonicalShapeBasicTest do
  @moduledoc """
  SIMPLIFIED TEST: Verifies canonical response shape for POST and GET endpoints.
  Tests that the POST returns the canonical structure immediately.
  """

  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  @canonical_required_keys [
    "meta",
    "analysis",
    "analysis_traits",
    "platform_intelligence",
    "interpretation",
    "counterfactuals",
    "counterfactuals_all",
    "explanations",
    "debug_available"
  ]

  setup do
    # Create test user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create API key for workspace
    {:ok, _api_key_record, raw_key} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "test-key",
        "created_by_id" => user.id
      })

    # Setup auth header
    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw_key}")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, workspace: workspace}
  end

  describe "POST /api/v1/analyze canonical response" do
    test "returns canonical skeleton immediately with 202 status", %{conn: conn} do
      # Submit analysis request
      response =
        conn
        |> post(~p"/api/v1/analyze", %{
          "content" => "Test content for canonical shape verification",
          "platform" => "x"
        })
        |> json_response(202)

      # Verify canonical structure
      assert_canonical_shape(response)

      # Verify status is in meta
      assert response["meta"]["status"] in ["pending", "processing"]

      # Verify we have an ID for polling
      assert response["meta"]["request_id"] != nil
    end

    test "canonical response includes all required fields even when processing", %{conn: conn} do
      # Submit analysis request
      response =
        conn
        |> post(~p"/api/v1/analyze", %{
          "content" => "Another test for field verification",
          "platform" => "linkedin"
        })
        |> json_response(202)

      # Verify specific field presence and types
      assert is_map(response["meta"])
      assert is_map(response["analysis"])
      assert response["analysis_traits"] == nil || is_map(response["analysis_traits"])
      assert is_map(response["platform_intelligence"])
      assert is_map(response["interpretation"])
      assert is_list(response["counterfactuals"])
      assert is_list(response["counterfactuals_all"])
      assert is_map(response["explanations"])
      assert is_boolean(response["debug_available"])

      # Verify interpretation has proper fields even when processing
      assert Map.has_key?(response["interpretation"], "summary")
      assert Map.has_key?(response["interpretation"], "headline")

      # Verify platform_intelligence structure
      assert Map.has_key?(response["platform_intelligence"], "platform")
      assert Map.has_key?(response["platform_intelligence"], "decision_gates")
      assert Map.has_key?(response["platform_intelligence"], "platform_scores")
    end

    test "multiple requests return consistent shape", %{conn: conn} do
      # Submit multiple requests
      responses =
        for i <- 1..3 do
          conn
          |> post(~p"/api/v1/analyze", %{
            "content" => "Test content #{i}",
            "platform" => "x"
          })
          |> json_response(202)
        end

      # All should have identical keys
      [first | rest] = responses
      first_keys = Map.keys(first) |> Enum.sort()

      for response <- rest do
        assert Map.keys(response) |> Enum.sort() == first_keys
      end

      # All should have canonical shape
      for response <- responses do
        assert_canonical_shape(response)
      end
    end
  end

  describe "GET /api/v1/analyses/:id polling behavior" do
    test "returns canonical shape for processing state after POST", %{workspace: workspace} do
      # Create API key for GET request
      user = user_fixture()

      {:ok, _api_key_record, raw_key} =
        Sparkline.Auth.create_api_key(workspace.id, %{
          "name" => "test-key-2",
          "created_by_id" => user.id
        })

      # First create an analysis via POST
      post_response =
        build_conn()
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/v1/analyze", %{
          "content" => "Test content for polling",
          "platform" => "x"
        })
        |> json_response(202)

      # Extract the ID
      analysis_id = post_response["meta"]["request_id"]
      assert analysis_id != nil

      # Now poll the GET endpoint with fresh connection
      get_response =
        build_conn()
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> put_req_header("content-type", "application/json")
        |> get(~p"/api/v1/analyses/#{analysis_id}")
        |> json_response(202)

      # Both responses should have identical shape
      assert_canonical_shape(get_response)

      # Keys should match exactly
      assert Map.keys(post_response) |> Enum.sort() == Map.keys(get_response) |> Enum.sort()
    end
  end

  # Helper to verify canonical shape
  defp assert_canonical_shape(response) do
    # Check all required top-level keys
    for key <- @canonical_required_keys do
      assert Map.has_key?(response, key),
             "Missing required canonical key '#{key}'. Keys present: #{inspect(Map.keys(response))}"
    end

    # Verify no extra keys (strict canonical shape)
    actual_keys = Map.keys(response) |> Enum.sort()
    expected_keys = @canonical_required_keys |> Enum.sort()

    assert actual_keys == expected_keys,
           "Unexpected keys in response. Expected: #{inspect(expected_keys)}, Got: #{inspect(actual_keys)}"
  end
end
