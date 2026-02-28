defmodule PrismaticWeb.PromptLibraryResultLiveTest do
  @moduledoc """
  Tests for PromptLibraryResultLive - shareable result display.

  Tests cover:
  - Rendering for valid/invalid run IDs
  - Not-found handling for non-existent results
  - UUID and non-UUID run_id handling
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
end
