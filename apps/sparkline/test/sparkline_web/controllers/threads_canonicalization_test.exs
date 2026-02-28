defmodule SparklineWeb.ThreadsCanonicalizationTest do
  use SparklineWeb.ConnCase
  import Phoenix.ConnTest
  import Mox

  alias Sparkline.TestHelpers

  setup :verify_on_exit!

  describe "threads platform canonicalization in response" do
    setup do
      TestHelpers.setup_epistemic_mocks()
      TestHelpers.setup_analyzer_mocks()
      :ok
    end

    test "platform=threads request returns no 'threads' strings in response JSON", %{conn: conn} do
      # Make request with platform="threads"
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test post for threads platform canonicalization",
          "platform" => "threads"
        })
        |> json_response(200)

      # Convert entire response to JSON string
      response_json = Jason.encode!(response)

      # Assert NO "threads" substring appears anywhere in response
      refute String.contains?(response_json, "threads"),
             "Found 'threads' in response JSON: #{response_json}"

      refute String.contains?(response_json, "Threads"),
             "Found 'Threads' in response JSON: #{response_json}"

      # Verify platform fields are "facebook"
      assert response["platform_intelligence"]["platform"] == "facebook"
      assert response["platform_intelligence"]["optimal_platform"] == "facebook"

      # If decision_gates exist, verify they use "facebook"
      if response["platform_intelligence"]["decision_gates"] do
        assert Map.has_key?(response["platform_intelligence"]["decision_gates"], "facebook")
        refute Map.has_key?(response["platform_intelligence"]["decision_gates"], "threads")
      end
    end

    test "platform=facebook and platform=threads produce identical responses", %{conn: conn} do
      # Request with platform="facebook"
      facebook_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test post for platform canonicalization",
          "platform" => "facebook"
        })
        |> json_response(200)

      # Request with platform="threads"
      threads_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test post for platform canonicalization",
          "platform" => "threads"
        })
        |> json_response(200)

      # Platform intelligence should be identical
      assert facebook_response["platform_intelligence"]["platform"] ==
               threads_response["platform_intelligence"]["platform"]

      assert facebook_response["platform_intelligence"]["optimal_platform"] ==
               threads_response["platform_intelligence"]["optimal_platform"]

      # Verify both say "facebook" not "threads"
      assert facebook_response["platform_intelligence"]["platform"] == "facebook"
      assert threads_response["platform_intelligence"]["platform"] == "facebook"
    end

    test "cross_posting_strategy never includes 'threads' as platform", %{conn: conn} do
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Amazing tech announcement!",
          "platform" => "threads"
        })
        |> json_response(200)

      cross_posting = response["platform_intelligence"]["cross_posting_strategy"]

      # Check all cross-posting platforms
      if cross_posting["primary"], do: refute(cross_posting["primary"] == "threads")
      if cross_posting["secondary"], do: refute(cross_posting["secondary"] == "threads")
      if cross_posting["tertiary"], do: refute(cross_posting["tertiary"] == "threads")

      # Check timing delays keys
      if cross_posting["timing_delays"] do
        refute Map.has_key?(cross_posting["timing_delays"], "threads")
      end
    end
  end
end
