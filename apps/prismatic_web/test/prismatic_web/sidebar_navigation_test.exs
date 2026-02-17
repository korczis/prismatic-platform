defmodule PrismaticWeb.SidebarNavigationTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduledoc """
  Dynamic sidebar regression test.
  Scrapes the sidebar from the root layout and verifies every link is accessible.
  """

  # Links to exclude from crawling (external, javascript, etc)
  @excluded_links [
    "#",
    "/",
    "javascript:void(0)",
    "/logout",
    "/ide-revamped", # Known issue or external ref maybe
    "https://",
    "http://"
  ]

  setup %{conn: conn} do
    # Register and login a user to access protected routes
    %{conn: conn, user: user} = register_and_log_in_user(%{conn: conn})
    %{conn: conn, user: user}
  end

  test "verify all sidebar links are accessible", %{conn: conn} do
    # 1. Access the main dashboard to render the sidebar
    # We use /dashboard as it's a standard protected route that uses the app layout
    {:ok, _view, html} = live(conn, "/dashboard")

    # 2. Scrape all links from the sidebar
    # The sidebar is within an <aside> tag or similar.
    # We'll look for all <a> tags within the designated sidebar area.
    # Adjust selector based on `app.html.heex`.
    sidebar_links =
      html
      |> Floki.parse_document!()
      |> Floki.find("aside#sidebar-navigation a")
      |> Enum.map(fn link -> Floki.attribute(link, "href") end)
      |> List.flatten()
      |> Enum.uniq()
      |> Enum.reject(fn href ->
        Enum.any?(@excluded_links, &String.starts_with?(href, &1))
      end)

    assert length(sidebar_links) > 0, "No sidebar links found! Check the selector."

    IO.puts("\nFound #{length(sidebar_links)} sidebar links to verify...")

    # 3. Iterate and verify each link
    Enum.each(sidebar_links, fn href ->
      IO.write("  Checking #{href}... ")
      verify_link(conn, href)
      IO.puts("OK")
    end)
  end

  defp verify_link(conn, href) do
    # Use attempt_visit to handle both LiveViews and regular controllers
    case attempt_visit(conn, href) do
      {:ok, _view, _html} ->
        :ok

      {:error, {:redirect, %{to: _}}} ->
        # Redirects are generally acceptable (e.g., to a specific tab)
        :ok

      {:error, {:live_redirect, %{to: _}}} ->
        :ok

      {:error, reason} ->
        # If live mount fails, try standard GET (for controllers)
        conn = get(conn, href)
        if conn.status in [200, 302] do
          :ok
        else
          flunk("Failed to access sidebar link: #{href}. Status: #{conn.status}. Reason: #{inspect(reason)}")
        end
    end
  end

  # Helper to robustly check routes
  defp attempt_visit(conn, path) do
    try do
      live(conn, path)
    rescue
      e -> {:error, e}
    catch
      :exit, _ -> {:error, :exit}
    end
  end
end
