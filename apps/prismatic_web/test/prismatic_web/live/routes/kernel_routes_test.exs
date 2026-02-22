defmodule PrismaticWeb.Live.Routes.KernelRoutesTest do
  @moduledoc """
  Route mount tests for Kernel pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /kernel mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/overview mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/blackboard mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/blackboard")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/agents mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/agents")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/llm mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/llm")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/llm/comparison mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/llm/comparison")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/llm/:backend mounts with sample backend", %{conn: conn} do
    backends = ["ollama", "openai", "anthropic"]

    for backend <- backends do
      result = live(conn, "/kernel/llm/#{backend}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for backend: #{backend}"
    end
  end

  @tag :skip_db
  test "GET /kernel/system mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/system")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/routes mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/routes")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/operations mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/operations")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/operations/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/kernel/operations/op-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/diagnostics mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/diagnostics")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/diagnostics/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/kernel/diagnostics/diag-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/adr mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/adr")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/adr/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/kernel/adr/adr-001")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/settings mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/settings")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/ai-platform mounts successfully", %{conn: conn} do
    result = live(conn, "/kernel/ai-platform")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /kernel/ai-platform/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/kernel/ai-platform/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
