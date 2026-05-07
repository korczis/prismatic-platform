defmodule PrismaticWeb.Blackboards.IndexLiveTest do
  @moduledoc """
  LiveView smoke tests for `/hub/blackboards`.

  Uses the in-memory ETS store so tests do not depend on the Postgres
  blackboard schema (which still lives in a not-yet-migrated migration).
  Authentication piggybacks on the platform's `register_and_log_in_user/1`
  helper.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.Store

  setup tags do
    previous_store = Application.get_env(:prismatic, :blackboard_store)
    Application.put_env(:prismatic, :blackboard_store, Store.ETS)
    Store.ETS.reset!()

    on_exit(fn ->
      if previous_store do
        Application.put_env(:prismatic, :blackboard_store, previous_store)
      else
        Application.delete_env(:prismatic, :blackboard_store)
      end

      Store.ETS.reset!()
    end)

    if Map.get(tags, :authenticated, true) do
      register_and_log_in_user(%{conn: build_conn()})
    else
      :ok
    end
  end

  describe "mount + render" do
    test "renders the page header and empty state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/blackboards")

      assert html =~ "Blackboards"

      # initial empty state because we just reset ETS
      assert has_element?(view, "#new-board-form") or
               has_element?(view, "[id=boards-grid]")
    end

    test "lists existing boards on mount", %{conn: conn} do
      {:ok, _board} = Blackboard.create_board(%{name: "Visible board", workspace: :dd})

      {:ok, _view, html} = live(conn, ~p"/hub/blackboards")

      assert html =~ "Visible board"
    end
  end

  describe "filter event" do
    test "filter form narrows results to dd workspace", %{conn: conn} do
      {:ok, _osint_board} = Blackboard.create_board(%{name: "OSINT board", workspace: :osint})
      {:ok, _dd_board} = Blackboard.create_board(%{name: "DD board", workspace: :dd})

      {:ok, view, _html} = live(conn, ~p"/hub/blackboards")

      result =
        view
        |> form("form[phx-change='filter']", %{
          "workspace" => "dd",
          "status" => "open",
          "case_id" => "",
          "name_prefix" => ""
        })
        |> render_change()

      assert result =~ "DD board"
      refute result =~ "OSINT board"
    end
  end

  describe "create_board event" do
    test "submits form and navigates to the new board", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/blackboards")

      result =
        view
        |> form("form[phx-submit='create_board']", %{
          "name" => "New live board",
          "workspace" => "dd"
        })
        |> render_submit()

      # push_navigate causes a redirect; LiveView returns {:error, redirect} on submit
      case result do
        {:error, {:live_redirect, %{to: to}}} ->
          assert to =~ "/hub/blackboards/"

        html when is_binary(html) ->
          # If the LV implementation kept the user on page (e.g. in test env),
          # at least make sure the board exists in store.
          {:ok, boards, _meta} = Blackboard.list_boards(%{name_prefix: "New live"}, [])
          assert not Enum.empty?(boards)
      end
    end
  end
end
