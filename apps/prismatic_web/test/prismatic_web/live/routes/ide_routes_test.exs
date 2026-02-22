defmodule PrismaticWeb.Live.Routes.IdeRoutesTest do
  @moduledoc """
  Route mount tests for IDE and development tool pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /ide mounts successfully", %{conn: conn} do
    result = live(conn, "/ide")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /ide/:pane mounts with valid panes", %{conn: conn} do
    panes = ["editor", "terminal", "files"]

    for pane <- panes do
      result = live(conn, "/ide/#{pane}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for pane: #{pane}"
    end
  end

  @tag :skip_db
  test "GET /ide-revamped mounts successfully", %{conn: conn} do
    result = live(conn, "/ide-revamped")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/frames mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/frames")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/docs mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/docs")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/knowledge_sources mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/knowledge_sources")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/activations mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/activations")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/performance mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/performance")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /blackboard/playground mounts successfully", %{conn: conn} do
    result = live(conn, "/blackboard/playground")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /knowledge/search mounts successfully", %{conn: conn} do
    result = live(conn, "/knowledge/search")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
