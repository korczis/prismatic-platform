defmodule PrismaticWeb.Live.Routes.GlossaryRoutesTest do
  @moduledoc """
  Route mount tests for Glossary pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /glossary mounts successfully", %{conn: conn} do
    result = live(conn, "/glossary")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /glossary/:term_id mounts with sample terms", %{conn: conn} do
    terms = ["ai-act", "nis2", "osint", "easm", "ai-governance"]

    for term <- terms do
      result = live(conn, "/glossary/#{term}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for term: #{term}"
    end
  end
end
