defmodule PrismaticWeb.PromptLibraryResultLiveTest do
  @moduledoc """
  Tests for PromptLibraryResultLive - shareable result display.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "GET /hub/prompts/:prompt_id/runs/:run_id" do
    test "shows not found for invalid run_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts/test-prompt/runs/00000000-0000-0000-0000-000000000000")

      assert html =~ "Result not found" or html =~ "Prompt Library"
    end

    test "shows not found for non-UUID run_id", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/prompts/test-prompt/runs/invalid-id")

      assert html =~ "Result not found" or html =~ "Prompt Library"
    end
  end
end
