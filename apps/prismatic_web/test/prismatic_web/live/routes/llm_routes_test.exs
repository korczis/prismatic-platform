defmodule PrismaticWeb.Live.Routes.LlmRoutesTest do
  @moduledoc """
  Route mount tests for LLM and Prompt Management pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /llm mounts successfully", %{conn: conn} do
    result = live(conn, "/llm")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/prompts mounts successfully", %{conn: conn} do
    result = live(conn, "/llm/prompts")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/manager mounts successfully", %{conn: conn} do
    result = live(conn, "/llm/manager")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/manager/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/llm/manager/test-prompt-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/hub mounts successfully", %{conn: conn} do
    result = live(conn, "/llm/hub")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/society/:society_id mounts with sample id", %{conn: conn} do
    result = live(conn, "/llm/society/test-society-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/agent/:agent_id mounts with sample id", %{conn: conn} do
    result = live(conn, "/llm/agent/test-agent-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/conversation/:conversation_id mounts with sample id", %{conn: conn} do
    result = live(conn, "/llm/conversation/test-conv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /prompt-ide mounts successfully", %{conn: conn} do
    result = live(conn, "/prompt-ide")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /prompts mounts successfully", %{conn: conn} do
    result = live(conn, "/prompts")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /prompts/:prompt_id mounts with sample id", %{conn: conn} do
    result = live(conn, "/prompts/test-prompt-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /prompts/:prompt_id/runs/:run_id mounts with sample ids", %{conn: conn} do
    result = live(conn, "/prompts/test-prompt-1/runs/run-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/costs mounts successfully", %{conn: conn} do
    result = live(conn, "/llm/costs")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm/costs/:tenant_id mounts with sample id", %{conn: conn} do
    result = live(conn, "/llm/costs/tenant-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /llm-pvm-repl mounts successfully", %{conn: conn} do
    result = live(conn, "/llm-pvm-repl")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /chat mounts successfully", %{conn: conn} do
    result = live(conn, "/chat")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
