#!/usr/bin/env elixir

# Extract routes from navigation.ex
# This script parses navigation.ex to find all route definitions

defmodule RouteExtractor do
  @navigation_file "apps/prismatic_web/lib/prismatic_web/components/navigation.ex"
  @router_file "apps/prismatic_web/lib/prismatic_web/router.ex"

  def run do
    IO.puts("=== Route Extraction Report ===\n")

    navigation_routes = extract_navigation_routes()
    router_routes = extract_router_routes()

    IO.puts("Navigation Routes Found: #{length(navigation_routes)}")
    IO.puts("Router Routes Found: #{length(router_routes)}\n")

    IO.puts("=== Navigation Routes ===")
    navigation_routes
    |> Enum.sort()
    |> Enum.with_index(1)
    |> Enum.each(fn {route, idx} ->
      IO.puts("#{idx}. #{route}")
    end)

    IO.puts("\n=== Router Routes ===")
    router_routes
    |> Enum.sort()
    |> Enum.with_index(1)
    |> Enum.each(fn {{route, type}, idx} ->
      IO.puts("#{idx}. #{type} #{route}")
    end)

    IO.puts("\n=== Validation ===")
    validate_routes(navigation_routes, router_routes)
  end

  defp extract_navigation_routes do
    case File.read(@navigation_file) do
      {:ok, content} ->
        # Extract all ~p"..." patterns
        Regex.scan(~r/~p"([^"]+)"/, content)
        |> Enum.map(fn [_, route] -> route end)
        |> Enum.uniq()
        |> Enum.sort()
      {:error, _} ->
        IO.puts("Error: Could not read #{@navigation_file}")
        []
    end
  end

  defp extract_router_routes do
    case File.read(@router_file) do
      {:ok, content} ->
        # Extract live "..." and get "..." patterns
        live_routes = Regex.scan(~r/live\s+"([^"]+)"/, content)
                     |> Enum.map(fn [_, route] -> {route, "live"} end)

        get_routes = Regex.scan(~r/get\s+"([^"]+)"/, content)
                    |> Enum.map(fn [_, route] -> {route, "get"} end)

        (live_routes ++ get_routes)
        |> Enum.uniq()
        |> Enum.sort()
      {:error, _} ->
        IO.puts("Error: Could not read #{@router_file}")
        []
    end
  end

  defp validate_routes(nav_routes, router_routes) do
    router_paths = Enum.map(router_routes, fn {path, _type} -> path end)

    # Check for routes in navigation but not in router
    missing_in_router = Enum.filter(nav_routes, fn nav_route ->
      not Enum.any?(router_paths, fn router_path ->
        routes_match?(nav_route, router_path)
      end)
    end)

    if Enum.empty?(missing_in_router) do
      IO.puts("✅ All navigation routes are defined in router")
    else
      IO.puts("❌ Routes in navigation but NOT in router:")
      Enum.each(missing_in_router, fn route ->
        IO.puts("   - #{route}")
      end)
    end
  end

  defp routes_match?(nav_route, router_route) do
    # Basic path matching (ignoring parameters)
    nav_base = String.replace(nav_route, ~r/:\w+/, ":param")
    router_base = String.replace(router_route, ~r/:\w+/, ":param")
    nav_base == router_base or nav_route == router_route
  end
end

RouteExtractor.run()