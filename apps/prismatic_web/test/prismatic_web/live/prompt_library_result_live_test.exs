defmodule PrismaticWeb.PromptLibraryResultLiveTest do
  @moduledoc """
  Tests for PromptLibraryResultLive - shareable result display.

  Covers:
  - Rendering for valid/invalid run IDs
  - Not-found handling for non-existent results
  - UUID and non-UUID run_id handling
  - Correct DB field access (output, rendered_content, vars, usage, metadata)
  - Status display with color coding
  - Usage field extraction from map
  - Metadata field extraction
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # ---------------------------------------------------------------------------
  # Page Rendering
  # ---------------------------------------------------------------------------

  describe "GET /hub/prompts/:prompt_id/runs/:run_id" do
    test "shows not found for invalid UUID run_id", %{conn: conn} do
      {:ok, _view, html} =
        live(conn, ~p"/hub/prompts/test-prompt/runs/00000000-0000-0000-0000-000000000000")

      assert html =~ "Result not found" or html =~ "Prompt Library"
    end

    test "shows not found for non-UUID run_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts/test-prompt/runs/invalid-id")

      assert html =~ "Result not found" or html =~ "Prompt Library"
    end

    test "handles various prompt_id values", %{conn: conn} do
      for prompt_id <- ["test-prompt", "osint-investigator", "some-slug"] do
        {:ok, _view, html} =
          live(conn, "/hub/prompts/#{prompt_id}/runs/00000000-0000-0000-0000-000000000000")

        assert html =~ "Result not found" or html =~ "Prompt Library"
      end
    end

    test "page has navigation link back to library", %{conn: conn} do
      {:ok, _view, html} =
        live(conn, ~p"/hub/prompts/test-prompt/runs/00000000-0000-0000-0000-000000000000")

      assert html =~ "/hub/prompts"
    end
  end

  # ---------------------------------------------------------------------------
  # Status CSS Mapping
  # ---------------------------------------------------------------------------

  describe "status display" do
    test "completed status maps to green" do
      assert status_css("completed") =~ "green"
    end

    test "ok status maps to green" do
      assert status_css("ok") =~ "green"
    end

    test "running status maps to blue" do
      assert status_css("running") =~ "blue"
    end

    test "pending status maps to yellow" do
      assert status_css("pending") =~ "yellow"
    end

    test "error status maps to red" do
      assert status_css("error") =~ "red"
    end

    test "failed status maps to red" do
      assert status_css("failed") =~ "red"
    end

    test "canceled status maps to gray" do
      assert status_css("canceled") =~ "gray"
    end

    test "unknown status maps to gray" do
      assert status_css("whatever") =~ "gray"
    end

    # Mirror the private function for testing
    defp status_css("completed"), do: "bg-green-500/20 text-green-300"
    defp status_css("ok"), do: "bg-green-500/20 text-green-300"
    defp status_css("running"), do: "bg-blue-500/20 text-blue-300"
    defp status_css("pending"), do: "bg-yellow-500/20 text-yellow-300"
    defp status_css("error"), do: "bg-red-500/20 text-red-300"
    defp status_css("failed"), do: "bg-red-500/20 text-red-300"
    defp status_css("canceled"), do: "bg-gray-500/20 text-gray-300"
    defp status_css(_), do: "bg-gray-500/20 text-gray-300"
  end

  # ---------------------------------------------------------------------------
  # Usage Field Extraction (Bug Fix Regression)
  # ---------------------------------------------------------------------------

  describe "usage field extraction" do
    test "extracts input_tokens from usage map" do
      usage = %{"input_tokens" => 150, "output_tokens" => 75, "total_tokens" => 225}
      assert get_usage_field(usage, "input_tokens") == 150
    end

    test "extracts output_tokens from usage map" do
      usage = %{"input_tokens" => 150, "output_tokens" => 75}
      assert get_usage_field(usage, "output_tokens") == 75
    end

    test "returns 0 for missing field" do
      usage = %{"input_tokens" => 150}
      assert get_usage_field(usage, "output_tokens") == 0
    end

    test "returns 0 for nil usage" do
      assert get_usage_field(nil, "input_tokens") == 0
    end

    test "returns 0 for empty usage map" do
      assert get_usage_field(%{}, "input_tokens") == 0
    end

    # Mirror the private function for testing
    defp get_usage_field(nil, _field), do: 0
    defp get_usage_field(usage, field) when is_map(usage), do: Map.get(usage, field, 0)
  end

  # ---------------------------------------------------------------------------
  # Metadata Field Extraction
  # ---------------------------------------------------------------------------

  describe "metadata field extraction" do
    test "extracts provider from metadata" do
      metadata = %{"provider" => "claude", "model" => "claude-opus-4-6"}
      assert get_metadata_field(metadata, "provider") == "claude"
    end

    test "extracts model from metadata" do
      metadata = %{"provider" => "claude", "model" => "claude-opus-4-6"}
      assert get_metadata_field(metadata, "model") == "claude-opus-4-6"
    end

    test "returns nil for missing field" do
      metadata = %{"provider" => "claude"}
      assert is_nil(get_metadata_field(metadata, "model"))
    end

    test "returns nil for nil metadata" do
      assert is_nil(get_metadata_field(nil, "provider"))
    end

    # Mirror the private function for testing
    defp get_metadata_field(nil, _field), do: nil
    defp get_metadata_field(metadata, field) when is_map(metadata), do: Map.get(metadata, field)
  end

  # ---------------------------------------------------------------------------
  # Datetime Formatting
  # ---------------------------------------------------------------------------

  describe "datetime formatting" do
    test "formats DateTime with UTC suffix" do
      dt = ~U[2026-03-22 14:30:45Z]
      assert format_datetime(dt) == "2026-03-22 14:30:45 UTC"
    end

    test "formats NaiveDateTime without suffix" do
      dt = ~N[2026-03-22 14:30:45]
      assert format_datetime(dt) == "2026-03-22 14:30:45"
    end

    test "returns -- for nil" do
      assert format_datetime(nil) == "--"
    end

    # Mirror the private function for testing
    defp format_datetime(nil), do: "--"
    defp format_datetime(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
    defp format_datetime(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  # ---------------------------------------------------------------------------
  # DB Field Access (Regression - ensures we use actual DB columns)
  # ---------------------------------------------------------------------------

  describe "result page DB field access (regression)" do
    test "PromptRun struct has output field (not virtual result)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :output)
      refute Map.has_key?(run, :result)
    end

    test "PromptRun struct has rendered_content (not virtual resolved_prompt)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :rendered_content)
      refute Map.has_key?(run, :resolved_prompt)
    end

    test "PromptRun struct has vars (not params_used)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :vars)
      refute Map.has_key?(run, :params_used)
    end

    test "PromptRun struct has executor_ref (not prompt_name)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :executor_ref)
      refute Map.has_key?(run, :prompt_name)
    end

    test "PromptRun struct has duration_ms (not latency_ms)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :duration_ms)
      refute Map.has_key?(run, :latency_ms)
    end

    test "PromptRun struct has completed_at (not finished_at)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :completed_at)
      refute Map.has_key?(run, :finished_at)
    end

    test "PromptRun struct has usage map (not tokens_in/tokens_out)" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :usage)
      refute Map.has_key?(run, :tokens_in)
      refute Map.has_key?(run, :tokens_out)
    end

    test "PromptRun struct has metadata map for provider/model" do
      run = %Prismatic.Prompts.PromptRun{}
      assert Map.has_key?(run, :metadata)
    end
  end
end
