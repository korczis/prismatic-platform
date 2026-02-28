defmodule SparklineWeb.ThreadsResponseCanonicalizationTest do
  @moduledoc """
  Test that platform="threads" produces response with ZERO "threads" strings in JSON.
  Everything should be canonicalized to "facebook".
  """

  use SparklineWeb.ConnCase
  import Phoenix.ConnTest

  describe "threads → facebook canonicalization in API response" do
    test "platform=threads request returns response with ZERO threads references", %{conn: conn} do
      # Make request with platform="threads"
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Testing threads platform canonicalization",
          "platform" => "threads"
        })

      assert conn.status == 200

      # Get the raw response body as string
      response_body = conn.resp_body

      # Assert NO "threads" (lowercase) appears anywhere in response
      refute String.contains?(response_body, "\"threads\""),
             "Found 'threads' in response JSON: #{inspect(response_body)}"

      # Also check for uppercase variant
      refute String.contains?(response_body, "Threads"),
             "Found 'Threads' in response JSON: #{inspect(response_body)}"

      # Parse JSON to verify specific fields
      response = Jason.decode!(response_body)

      # Check platform_intelligence fields
      assert response["platform_intelligence"]["platform"] == "facebook"

      # If optimal_platform exists, it should also be facebook or another platform, not threads
      if response["platform_intelligence"]["optimal_platform"] do
        refute response["platform_intelligence"]["optimal_platform"] == "threads"
      end

      # Check cross_posting_strategy doesn't include threads
      if cross_posting = response["platform_intelligence"]["cross_posting_strategy"] do
        refute cross_posting["primary"] == "threads"
        refute cross_posting["secondary"] == "threads"
        refute cross_posting["tertiary"] == "threads"
      end
    end

    test "platform=threads and platform=facebook produce identical platform intelligence", %{
      conn: conn
    } do
      # Request with platform="threads"
      threads_conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Testing platform canonicalization equivalence",
          "platform" => "threads"
        })

      # Request with platform="facebook"
      facebook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Testing platform canonicalization equivalence",
          "platform" => "facebook"
        })

      assert threads_conn.status == 200
      assert facebook_conn.status == 200

      threads_response = Jason.decode!(threads_conn.resp_body)
      facebook_response = Jason.decode!(facebook_conn.resp_body)

      # Platform fields should be identical
      assert threads_response["platform_intelligence"]["platform"] ==
               facebook_response["platform_intelligence"]["platform"]

      assert threads_response["platform_intelligence"]["platform"] == "facebook"
    end
  end
end
