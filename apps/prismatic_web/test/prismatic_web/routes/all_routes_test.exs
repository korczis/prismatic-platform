defmodule PrismaticWeb.AllRoutesTest do
  @moduledoc """
  Dynamic test to verify all routes in the application.
  Introspects PrismaticWeb.Router and attempts to hit every GET route.
  """
  use PrismaticWeb.ConnCase, async: true

  # Define excluded prefixes or specific paths (e.g., websocket endpoints, highly dynamic paths)
  @excluded_prefixes ["/dev", "/phoenix", "/api"]
  @excluded_paths []

  setup %{conn: conn} do
    # Authenticate user
    user = PrismaticWeb.AccountsFixtures.user_fixture()
    conn = log_in_user(conn, user)
    %{conn: conn, user: user}
  end

  test "verify 100% GET routes coverage", %{conn: conn} do
    all_routes = PrismaticWeb.Router.__routes__()

    get_routes =
      all_routes
      |> Enum.filter(fn route -> route.verb == :get end)
      |> Enum.reject(fn route ->
        Enum.any?(@excluded_prefixes, &String.starts_with?(route.path, &1)) or
          route.path in @excluded_paths
      end)

    IO.puts("\nFound #{length(get_routes)} routes to verify...")

    results =
      for route <- get_routes do
        verify_route(conn, route)
      end

    failures = Enum.filter(results, fn {status, _} -> status == :error end)

    if length(failures) > 0 do
      IO.puts("\nFAILED ROUTES:")
      Enum.each(failures, fn {:error, {path, reason}} -> IO.puts("  #{path}: #{inspect(reason)}") end)
      flunk("Failed to verify #{length(failures)} routes.")
    else
      IO.puts("\nAll #{length(get_routes)} routes verified successfully.")
    end
  end

  defp verify_route(conn, route) do
    # Handle dynamic segments like :id
    path = generate_mock_path(route.path)

    try do
      conn = get(conn, path)

      if conn.status in [200, 302] do
        {:ok, path}
      else
        {:error, {path, "Status #{conn.status}"}}
      end
    rescue
      e -> {:error, {path, e}}
    catch
      :exit, _ -> {:error, {path, :exit}}
    end
  end

  defp generate_mock_path(path) do
    # Replace common dynamic segments with valid-ish mock data
    path
    # Random UUID
    |> String.replace(":id", "e0a6d594-3993-4537-8736-474962779148")
    |> String.replace(":type", "person")
    |> String.replace(":slug", "example-slug")
    |> String.replace(":visitor_id", "vis_123456789")
  end
end
