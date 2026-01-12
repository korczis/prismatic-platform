defmodule SparklineWeb.SparklineAnalyzeThreadsCanonicalizationTest do
  @moduledoc """
  Test that platform="threads" properly canonicalizes to "facebook" in all response fields.
  This ensures zero occurrences of "threads" string in user-facing JSON response.
  """
  use SparklineWeb.ConnCase, async: false

  setup do
    # No special setup needed for this test
    {:ok, %{}}
  end

  describe "threads -> facebook canonicalization" do
    test "platform=threads produces response with zero 'threads' strings", %{conn: conn} do
      params = %{
        "content" => "Check out this amazing new tech innovation! 🚀",
        "platform" => "threads"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/sparkline/analyze", params)

      assert json_response = json_response(conn, 200)

      # Convert entire JSON response to string and check for "threads"
      response_string = Jason.encode!(json_response)

      # The only acceptable occurrence of "threads" is in raw_platform telemetry
      # Remove that field for the check
      sanitized_response =
        json_response
        |> put_in(["meta", "input_metadata", "raw_platform"], nil)

      sanitized_string = Jason.encode!(sanitized_response)

      # Assert no "threads" string in user-facing response
      refute String.contains?(sanitized_string, "threads"),
             "Found 'threads' in response: #{inspect_threads_occurrences(response_string)}"

      # Verify platform is canonicalized to facebook
      assert json_response["meta"]["platform"] == "facebook"
      assert json_response["platform_intelligence"]["platform"] == "facebook"

      assert json_response["platform_intelligence"]["optimal_platform"] in [
               "facebook",
               "x",
               "linkedin",
               "instagram",
               "tiktok"
             ]

      # Cross-posting strategy should also use canonical names
      if cross_posting = json_response["platform_intelligence"]["cross_posting_strategy"] do
        if cross_posting["primary"], do: refute(cross_posting["primary"] == "threads")
        if cross_posting["secondary"], do: refute(cross_posting["secondary"] == "threads")
        if cross_posting["tertiary"], do: refute(cross_posting["tertiary"] == "threads")

        # Check reasoning text doesn't mention threads
        if reasoning = cross_posting["reasoning"] do
          refute String.contains?(reasoning, "threads"),
                 "Found 'threads' in reasoning: #{reasoning}"
        end
      end

      # Check explanations don't mention threads
      if explanations = json_response["explanations"] do
        if why = explanations["why"] do
          why_string = Jason.encode!(why)

          refute String.contains?(why_string, "threads"),
                 "Found 'threads' in explanations.why: #{why_string}"
        end
      end
    end

    test "platform=threads and platform=facebook produce identical intelligence", %{conn: conn} do
      base_content = "Amazing tech breakthrough in AI! 🤖 #innovation"

      # Request with platform=threads
      threads_conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/sparkline/analyze", %{
          "content" => base_content,
          "platform" => "threads"
        })

      threads_response = json_response(threads_conn, 200)

      # Request with platform=facebook
      facebook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/sparkline/analyze", %{
          "content" => base_content,
          "platform" => "facebook"
        })

      facebook_response = json_response(facebook_conn, 200)

      # Platform intelligence should be identical (except request_id)
      assert threads_response["platform_intelligence"]["platform"] ==
               facebook_response["platform_intelligence"]["platform"]

      assert threads_response["platform_intelligence"]["optimal_platform"] ==
               facebook_response["platform_intelligence"]["optimal_platform"]

      # Meta platform should both be "facebook"
      assert threads_response["meta"]["platform"] == "facebook"
      assert facebook_response["meta"]["platform"] == "facebook"
    end
  end

  # Helper to find and display where "threads" appears in response
  defp inspect_threads_occurrences(response_string) do
    response_string
    |> String.split("threads")
    |> Enum.zip(Stream.iterate(0, &(&1 + 1)))
    |> Enum.drop(1)
    |> Enum.map(fn {after_text, _idx} ->
      before_text =
        response_string
        |> String.split("threads")
        |> Enum.at(_idx)
        |> String.slice(-50..-1)

      "...#{before_text}threads#{String.slice(after_text, 0..50)}..."
    end)
    |> Enum.take(3)
    |> Enum.join("\n")
  end
end
