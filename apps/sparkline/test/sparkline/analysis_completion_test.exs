defmodule Sparkline.AnalysisCompletionTest do
  @moduledoc """
  Integration test to verify analyses complete deterministically within 2 seconds.
  Tests the complete flow: POST → processing → completed/failed status.
  """
  use SparklineWeb.ConnCase, async: true
  import Sparkline.Factory

  alias Sparkline.Analysis
  alias Sparkline.Auth
  alias Sparkline.Repo

  describe "analysis completion integration" do
    test "POST /api/v1/analyze completes within 2 seconds in lite mode", %{conn: conn} do
      # Create workspace and API key with the EXACT UUIDs that dev bypass uses
      dev_uuid = "00000000-0000-0000-0000-000000000000"
      owner = insert(:user)

      # Insert workspace with the dev bypass UUID
      {:ok, workspace} =
        Repo.insert(%Sparkline.Workspace.Workspace{
          id: dev_uuid,
          name: "Test Workspace",
          slug: "test-workspace",
          owner_id: owner.id
        })

      # Insert API key with the dev bypass UUID
      {:ok, api_key} =
        Repo.insert(%Sparkline.Auth.ApiKey{
          id: dev_uuid,
          workspace_id: workspace.id,
          created_by_id: owner.id,
          name: "Development Bypass Key",
          permissions: ["*"],
          key_hash: "dev_bypass_hash",
          key_prefix: "sk_dev"
        })

      # Enable dev bypass for testing
      original_config = Application.get_env(:sparkline, :dev_api_bypass)
      Application.put_env(:sparkline, :dev_api_bypass, true)

      on_exit(fn ->
        Application.put_env(:sparkline, :dev_api_bypass, original_config)
      end)

      # POST analysis request
      start_time = System.monotonic_time(:millisecond)

      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> post("/api/v1/analyze", %{
          content: "This is a test for analysis completion",
          mode: "lite"
        })

      # Verify successful creation
      assert %{"data" => data} = json_response(conn, 202)
      analysis_id = data["id"]
      assert data["status"] == "pending"

      # Poll for completion (max 2 seconds as per user requirement)
      completion_result = poll_for_completion(analysis_id, 2000, 100)
      elapsed_time = System.monotonic_time(:millisecond) - start_time

      # Assertions
      assert completion_result != :timeout, "Analysis timed out after 2 seconds"
      assert elapsed_time <= 2000, "Analysis took #{elapsed_time}ms, expected <= 2000ms"

      # Verify final state
      analysis = Analysis.get_analysis(analysis_id)
      assert analysis != nil

      assert analysis.status in ["completed", "failed"],
             "Expected completed/failed, got: #{analysis.status}"

      # If failed, verify error details are present
      if analysis.status == "failed" do
        assert analysis.failed_at != nil, "failed_at timestamp should be set"
        assert analysis.error_message != nil, "error_message should be set"
      end

      # If completed, verify result is present
      if analysis.status == "completed" do
        assert analysis.completed_at != nil, "completed_at timestamp should be set"
        assert analysis.result_data != nil, "result_data should be set"
      end

      # Verify started_at is always set for processing
      assert analysis.started_at != nil, "started_at timestamp should be set"

      IO.puts("✅ Analysis completed in #{elapsed_time}ms with status: #{analysis.status}")
    end

    test "analysis never gets stuck in processing status", %{conn: conn} do
      # Create workspace and API key with the EXACT UUIDs that dev bypass uses
      dev_uuid = "00000000-0000-0000-0000-000000000000"
      owner = insert(:user)

      # Insert workspace with the dev bypass UUID
      {:ok, workspace} =
        Repo.insert(%Sparkline.Workspace.Workspace{
          id: dev_uuid,
          name: "Test Workspace",
          slug: "test-workspace",
          owner_id: owner.id
        })

      # Insert API key with the dev bypass UUID
      {:ok, _api_key} =
        Repo.insert(%Sparkline.Auth.ApiKey{
          id: dev_uuid,
          workspace_id: workspace.id,
          created_by_id: owner.id,
          name: "Development Bypass Key",
          permissions: ["*"],
          key_hash: "dev_bypass_hash",
          key_prefix: "sk_dev"
        })

      # Enable dev bypass for testing
      original_config = Application.get_env(:sparkline, :dev_api_bypass)
      Application.put_env(:sparkline, :dev_api_bypass, true)

      on_exit(fn ->
        Application.put_env(:sparkline, :dev_api_bypass, original_config)
      end)

      # Create multiple analyses to test robustness
      analysis_ids =
        for i <- 1..3 do
          conn =
            conn
            |> put_req_header("accept", "application/json")
            |> post("/api/v1/analyze", %{
              content: "Test content #{i} for stuck processing verification",
              mode: "lite"
            })

          response = json_response(conn, 202)
          response["data"]["id"]
        end

      # Wait for all to complete (3 seconds max)
      Enum.each(analysis_ids, fn id ->
        result = poll_for_completion(id, 3000, 100)
        assert result != :timeout, "Analysis #{id} stuck in processing"

        analysis = Analysis.get_analysis(id)
        assert analysis.status != "processing", "Analysis #{id} stuck in processing status"
      end)

      IO.puts("✅ All #{length(analysis_ids)} analyses completed without getting stuck")
    end
  end

  # Helper function to poll for completion
  defp poll_for_completion(analysis_id, max_time_ms, poll_interval_ms) do
    start_time = System.monotonic_time(:millisecond)

    poll_loop(analysis_id, start_time, max_time_ms, poll_interval_ms)
  end

  defp poll_loop(analysis_id, start_time, max_time_ms, poll_interval_ms) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed >= max_time_ms do
      :timeout
    else
      analysis = Analysis.get_analysis(analysis_id)

      case analysis.status do
        status when status in ["completed", "failed"] ->
          :completed

        _ ->
          :timer.sleep(poll_interval_ms)
          poll_loop(analysis_id, start_time, max_time_ms, poll_interval_ms)
      end
    end
  end
end
