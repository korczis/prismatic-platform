defmodule SparklineWeb.Api.V1.SimpleParityTest do
  @moduledoc """
  Simple test to verify async analysis works and has correct keys.
  """

  use SparklineWeb.ConnCase, async: false
  import Sparkline.CanonicalFixtures
  alias Sparkline.Analysis

  describe "simple parity test" do
    setup do
      api_key = create_api_key_with_workspace()
      workspace = Sparkline.Repo.get!(Sparkline.Workspace.Workspace, api_key.workspace_id)
      %{workspace: workspace, api_key: api_key}
    end

    test "async analysis completes and has basic structure", %{
      workspace: workspace,
      api_key: api_key
    } do
      # Create async analysis with interpret=true
      params = %{
        "content" => "Test content for viral analysis",
        "platform" => "x",
        "mode" => "core",
        "interpret" => "true"
      }

      conn = build_conn() |> put_req_header("authorization", "Bearer #{api_key.key}")

      # Create analysis via API key endpoint
      resp = post(conn, "/api/v1/analyze", params)
      assert %{"data" => %{"id" => analysis_id}} = json_response(resp, 202)

      # Wait for completion
      completed_analysis = wait_for_completion(analysis_id, workspace.id, 30)
      assert completed_analysis.status == "completed"

      # Get result
      get_resp = get(conn, "/api/v1/analyses/#{analysis_id}")
      assert get_resp.status == 200

      result = json_response(get_resp, 200)["data"]["result"]

      # Basic structure checks
      assert is_map(result)
      assert Map.has_key?(result, "meta")
      assert Map.has_key?(result, "analysis")

      IO.puts("=== RESULT STRUCTURE ===")
      IO.puts("Keys: #{inspect(Map.keys(result))}")

      if result["analysis_traits"] do
        IO.puts("analysis_traits keys: #{inspect(Map.keys(result["analysis_traits"]))}")

        if result["analysis_traits"]["virality_scores"] do
          IO.puts(
            "virality_scores keys: #{inspect(Map.keys(result["analysis_traits"]["virality_scores"]))}"
          )
        end
      end
    end
  end

  defp wait_for_completion(analysis_id, workspace_id, max_attempts) do
    wait_for_completion_helper(analysis_id, workspace_id, 0, max_attempts)
  end

  defp wait_for_completion_helper(analysis_id, workspace_id, attempt, max_attempts) do
    if attempt >= max_attempts do
      raise "Analysis did not complete within #{max_attempts} attempts"
    end

    case Analysis.get_analysis_for_workspace(analysis_id, workspace_id) do
      %{status: "completed"} = analysis ->
        analysis

      %{status: "failed"} = analysis ->
        raise "Analysis failed: #{analysis.error_message}"

      _ ->
        Process.sleep(1000)
        wait_for_completion_helper(analysis_id, workspace_id, attempt + 1, max_attempts)
    end
  end
end
