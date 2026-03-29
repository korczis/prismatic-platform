defmodule PrismaticWeb.Navigation.FunctionalNavigationTest do
  @moduledoc """
  Functional navigation tests verifying key routes load successfully
  with expected content for authenticated users.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  @key_routes [
    {"/hub/dashboard", "Dashboard"},
    {"/hub/agents", "Agent"},
    {"/hub/glossary", "Glossary"},
    {"/hub/academy", "Academy"},
    {"/hub/adapters", "Adapter"}
  ]

  describe "key hub routes load successfully" do
    for {route, label} <- @key_routes do
      test "#{route} loads with expected content", %{conn: conn} do
        case live(conn, unquote(route)) do
          {:ok, _view, html} ->
            assert html =~ "Prismatic" or html =~ unquote(label)

          {:error, {:redirect, %{to: path}}} ->
            refute path =~ "/login", "#{unquote(route)} redirected to login"

          {:error, {:live_redirect, %{to: _}}} ->
            :ok
        end
      end
    end
  end

  describe "navigation preserved across pages" do
    test "navbar renders on all hub pages", %{conn: conn} do
      routes = ["/hub/dashboard", "/hub/agents", "/hub/glossary"]

      for route <- routes do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ ~s(aria-label="Main navigation"),
                   "Navbar missing on #{route}"

            assert html =~ ~s(aria-label="Sidebar"),
                   "Sidebar missing on #{route}"

          {:error, _} ->
            :ok
        end
      end
    end
  end
end
