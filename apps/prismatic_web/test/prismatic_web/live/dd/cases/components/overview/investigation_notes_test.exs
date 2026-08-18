defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationNotesTest do
  @moduledoc """
  Render-only tests for the Phase 11 / M5M Task 2 component
  `Components.Overview.InvestigationNotes`. Locks down the three
  visual states (edit-mode, populated-read-mode, empty-read-mode)
  and the three event bindings (edit_notes / save_notes / cancel_notes).

  First stateful function-component target — assertions verify the
  `@editing_notes` toggle drives the Edit-button vs form contract.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.InvestigationNotes

  describe "InvestigationNotes — read mode (editing_notes: false)" do
    test "renders Edit button + markdown content when notes is non-empty" do
      html =
        render_component(&InvestigationNotes.investigation_notes/1,
          editing_notes: false,
          notes: "**bold note**"
        )

      assert html =~ ~s(phx-click="edit_notes")
      assert html =~ ">Edit<"
      # Markdown rendered (markdown wraps **bold** in <strong>)
      assert html =~ "<strong>"
      assert html =~ "bold note"
      refute html =~ ~s(phx-submit="save_notes")
    end

    test "renders empty-state prompt when notes is empty string" do
      html =
        render_component(&InvestigationNotes.investigation_notes/1,
          editing_notes: false,
          notes: ""
        )

      assert html =~ "No notes yet"
      assert html =~ "Click Edit"
      # Edit button still visible in empty read-mode
      assert html =~ ~s(phx-click="edit_notes")
    end
  end

  describe "InvestigationNotes — edit mode (editing_notes: true)" do
    test "renders form with textarea, Cancel + Save buttons; hides Edit button" do
      html =
        render_component(&InvestigationNotes.investigation_notes/1,
          editing_notes: true,
          notes: "current draft"
        )

      assert html =~ ~s(phx-submit="save_notes")
      assert html =~ ~s(phx-click="cancel_notes")
      assert html =~ "<textarea"
      assert html =~ "current draft"
      assert html =~ "Save Notes"
      assert html =~ "Cancel"
      # Edit button hidden when editing
      refute html =~ ~s(phx-click="edit_notes")
    end
  end

  describe "InvestigationNotes — section header" do
    test "always renders the section header" do
      for editing? <- [true, false] do
        html =
          render_component(&InvestigationNotes.investigation_notes/1,
            editing_notes: editing?,
            notes: "x"
          )

        assert html =~ ~r/<h3[^>]*>\s*Investigation Notes\s*<\/h3>/
      end
    end
  end
end
