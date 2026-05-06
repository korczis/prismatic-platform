defmodule PrismaticWeb.Blackboards.BoardLiveTest do
  @moduledoc """
  LiveView smoke tests for `/hub/blackboards/:id`, the tab variant, and the
  case-bound route. Same conventions as `IndexLiveTest`.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.Store

  setup tags do
    previous = Application.get_env(:prismatic, :blackboard_store)
    Application.put_env(:prismatic, :blackboard_store, Store.ETS)
    Store.ETS.reset!()

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic, :blackboard_store, previous)
      else
        Application.delete_env(:prismatic, :blackboard_store)
      end

      Store.ETS.reset!()
    end)

    {:ok, board} = Blackboard.create_board(%{name: "Smoke board", workspace: :dd})

    {:ok, _claim} =
      Blackboard.append_entry(board.id, %{
        type: :claim,
        body: %{"statement" => "subject is solvent"}
      })

    if Map.get(tags, :authenticated, true) do
      ctx = register_and_log_in_user(%{conn: build_conn()})
      Map.put(ctx, :board, board)
    else
      %{board: board}
    end
  end

  describe "mount + render (canonical route)" do
    test "renders board name and overview tab", %{conn: conn, board: board} do
      {:ok, view, html} = live(conn, ~p"/hub/blackboards/#{board.id}")
      assert html =~ board.name
      assert has_element?(view, "[role='tablist']")
    end

    test "renders redirect for unknown board", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: to}}} =
               live(conn, ~p"/hub/blackboards/00000000-0000-0000-0000-000000000000")

      assert to =~ "/hub/blackboards"
    end
  end

  describe "tab navigation" do
    test "switches to entries tab via deep-link route", %{conn: conn, board: board} do
      {:ok, view, _html} = live(conn, ~p"/hub/blackboards/#{board.id}/tabs/entries")
      assert has_element?(view, "[role='tablist']")
      assert render(view) =~ "subject is solvent"
    end

    test "switch_tab event updates active tab", %{conn: conn, board: board} do
      {:ok, view, _html} = live(conn, ~p"/hub/blackboards/#{board.id}")

      view
      |> element("[role='tablist'] button[phx-value-tab='timeline']")
      |> render_click()

      html = render(view)
      assert html =~ "Timeline" or html =~ "timeline"
    end
  end

  describe "append entry event" do
    test "appends a human note via the inline form", %{conn: conn, board: board} do
      {:ok, view, _html} = live(conn, ~p"/hub/blackboards/#{board.id}")

      view
      |> render_click("toggle_append_form")

      view
      |> form("form[phx-submit='append_entry']", %{
        "type" => "human_note",
        "primary_field" => "smoke test note"
      })
      |> render_submit()

      # Verify via store (broadcast may or may not have arrived yet in async)
      {:ok, entries, _meta} = Blackboard.list_entries(board.id, %{type: :human_note})
      assert Enum.any?(entries, &(get_in(&1.body, ["text"]) == "smoke test note"))
    end
  end

  describe "case-bound route" do
    test "creates board on demand when none exists for case", %{conn: conn} do
      case_id = "2026-05-06-smoke-case"

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_id}/blackboard")
      assert html =~ "Blackboard"

      {:ok, boards, _meta} = Blackboard.list_boards(%{case_id: case_id})
      assert length(boards) == 1
    end

    test "reuses an existing board for the same case", %{conn: conn} do
      case_id = "2026-05-06-existing-case"
      {:ok, original} = Blackboard.ensure_board_for_case(case_id)

      {:ok, _view, _html} = live(conn, ~p"/hub/dd/cases/#{case_id}/blackboard")

      {:ok, boards, _meta} = Blackboard.list_boards(%{case_id: case_id})
      assert length(boards) == 1
      assert hd(boards).id == original.id
    end
  end
end
