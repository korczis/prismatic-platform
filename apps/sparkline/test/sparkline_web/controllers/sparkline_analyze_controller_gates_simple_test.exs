defmodule SparklineWeb.SparklineAnalyzeControllerGatesSimpleTest do
  @moduledoc """
  Simple test to verify that the new decision_gates fields are present in the API response.
  Uses real analysis without mocks.
  """

  use SparklineWeb.ConnCase, async: false
  import Phoenix.ConnTest
  import SparklineWeb.SparklineApiTestHelpers

  @endpoint SparklineWeb.Endpoint

  setup %{conn: conn} do
    # Set up authenticated connection with API key
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "platform decision gates fields" do
    test "response includes decision_gates and decision_gates_summary fields", %{conn: conn} do
      # Use real content that will trigger platform gates evaluation
      request_body = %{
        "content" => "Just launched our AI feature that reduces costs by 80%. Amazing results!",
        "platform" => "linkedin"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", request_body)

      response = json_response(conn, 200)

      # Verify platform_intelligence section exists
      assert platform_intel = response["platform_intelligence"]

      # Verify NEW decision_gates field exists (may be empty if no gates data)
      assert Map.has_key?(platform_intel, "decision_gates")
      decision_gates = platform_intel["decision_gates"]
      assert is_map(decision_gates)

      # Verify NEW decision_gates_summary field exists
      assert Map.has_key?(platform_intel, "decision_gates_summary")
      summary = platform_intel["decision_gates_summary"]
      assert is_map(summary)

      # Check summary structure (may have nil values if no gates data)
      assert Map.has_key?(summary, "best_platform")
      assert Map.has_key?(summary, "best_platform_probability")
      assert Map.has_key?(summary, "average_gate_probability")
      assert Map.has_key?(summary, "viral_potential_detected")
      assert Map.has_key?(summary, "recommended_platforms")
      assert is_list(summary["recommended_platforms"])

      # Verify legacy fields still exist (backward compatibility)
      assert Map.has_key?(platform_intel, "platform")
      assert Map.has_key?(platform_intel, "rules_applied")
      assert Map.has_key?(platform_intel, "gates_passed")
      assert Map.has_key?(platform_intel, "optimal_platform")
      assert Map.has_key?(platform_intel, "platform_scores")
      assert Map.has_key?(platform_intel, "cross_posting_strategy")
      assert Map.has_key?(platform_intel, "platform_specific_edits")

      # If decision_gates has data, verify the structure
      if map_size(decision_gates) > 0 do
        # Get one platform's data to check structure
        {platform_name, platform_data} = Enum.at(decision_gates, 0)

        # Platform name should be a string
        assert is_binary(platform_name)

        # Platform data should have gate evaluation fields
        assert is_map(platform_data)

        # Common fields that should exist in gate evaluation
        if Map.has_key?(platform_data, "gate_pass_probability") do
          assert is_number(platform_data["gate_pass_probability"])
        end
      end
    end

    test "handles different platforms correctly", %{conn: conn} do
      platforms = ["linkedin", "x", "instagram", "tiktok"]

      for platform <- platforms do
        request_body = %{
          "content" => "Testing platform gates for #{platform}",
          "platform" => platform
        }

        response_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", request_body)

        response = json_response(response_conn, 200)
        platform_intel = response["platform_intelligence"]

        # Should have the new fields for all platforms
        assert Map.has_key?(platform_intel, "decision_gates")
        assert Map.has_key?(platform_intel, "decision_gates_summary")

        # Platform field should match request
        assert platform_intel["platform"] == platform
      end
    end
  end
end
