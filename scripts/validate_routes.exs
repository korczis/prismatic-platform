#!/usr/bin/env elixir

# Comprehensive Route Validation Script
# Validates all navigation routes against router definitions

defmodule RouteValidator do
  @navigation_file "apps/prismatic_web/lib/prismatic_web/components/navigation.ex"
  @router_file "apps/prismatic_web/lib/prismatic_web/router.ex"

  defmodule Route do
    defstruct [
      :path,
      :label,
      :description,
      :category,
      :dropdown,
      :icon,
      :enabled,
      :line_number
    ]
  end

  def run do
    IO.puts("╔══════════════════════════════════════════════════════════╗")
    IO.puts("║         ROUTE VALIDATION & INVENTORY REPORT              ║")
    IO.puts("╚══════════════════════════════════════════════════════════╝\n")

    navigation_routes = extract_navigation_routes()
    router_routes = extract_router_routes()

    generate_summary(navigation_routes, router_routes)
    validate_routes(navigation_routes, router_routes)
    generate_route_inventory(navigation_routes, router_routes)
  end

  defp extract_navigation_routes do
    case File.read(@navigation_file) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        # Extract routes with context
        Regex.scan(~r/~p"([^"]+)"/, content)
        |> Enum.map(fn [_, route] ->
          line_num = find_line_number(lines, route)
          context = extract_context(lines, line_num)

          %Route{
            path: route,
            label: extract_label(context),
            description: extract_description(context),
            category: categorize_route(route),
            dropdown: extract_dropdown(context, route),
            icon: extract_icon(context),
            enabled: !String.contains?(context, "#"),
            line_number: line_num
          }
        end)
        |> Enum.uniq_by(& &1.path)
        |> Enum.sort_by(& &1.path)

      {:error, reason} ->
        IO.puts("❌ Error reading #{@navigation_file}: #{inspect(reason)}")
        []
    end
  end

  defp extract_router_routes do
    case File.read(@router_file) do
      {:ok, content} ->
        # Extract all route definitions with type
        live_routes = Regex.scan(~r/live\s+"([^"]+)",\s+(\w+)/, content)
                     |> Enum.map(fn [_, path, module] -> {path, "live", module} end)

        get_routes = Regex.scan(~r/get\s+"([^"]+)",\s+(\w+)/, content)
                    |> Enum.map(fn [_, path, controller] -> {path, "get", controller} end)

        (live_routes ++ get_routes)
        |> Enum.uniq_by(fn {path, _type, _module} -> path end)
        |> Enum.sort()

      {:error, reason} ->
        IO.puts("❌ Error reading #{@router_file}: #{inspect(reason)}")
        []
    end
  end

  defp find_line_number(lines, route) do
    lines
    |> Enum.with_index(1)
    |> Enum.find_value(fn {line, num} ->
      if String.contains?(line, ~s(~p"#{route}")), do: num
    end) || 0
  end

  defp extract_context(lines, line_num) do
    start_line = max(0, line_num - 5)
    end_line = min(length(lines) - 1, line_num + 2)

    lines
    |> Enum.slice(start_line..end_line)
    |> Enum.join("\n")
  end

  defp extract_label(context) do
    cond do
      match = Regex.run(~r/<\.link[^>]*>([^<]+)</, context) ->
        List.last(match) |> String.trim()
      match = Regex.run(~r/<span[^>]*>([^<]+)</, context) ->
        List.last(match) |> String.trim()
      true ->
        "Unknown"
    end
  end

  defp extract_description(context) do
    # Try to extract from comments or aria-label
    cond do
      match = Regex.run(~r/aria-label="([^"]+)"/, context) ->
        List.last(match)
      match = Regex.run(~r/#\s*([^\n]+)/, context) ->
        List.last(match) |> String.trim()
      true ->
        ""
    end
  end

  defp extract_dropdown(context, route) do
    cond do
      String.contains?(context, "dashboard-dropdown") -> "dashboard-dropdown"
      String.contains?(context, "llm-dropdown") -> "llm-dropdown"
      String.contains?(context, "storage-dropdown") -> "storage-dropdown"
      String.contains?(context, "osint-dropdown") -> "osint-dropdown"
      String.contains?(context, "enterprise-dropdown") -> "enterprise-dropdown"
      String.contains?(context, "legal-dropdown") -> "legal-dropdown"
      String.contains?(context, "agents-dropdown") -> "agents-dropdown"
      String.contains?(context, "operations-dropdown") -> "operations-dropdown"
      String.contains?(route, "/dashboard") -> "dashboard-dropdown"
      String.contains?(route, "/llm") -> "llm-dropdown"
      String.contains?(route, "/adapters") || String.contains?(route, "/storage") -> "storage-dropdown"
      String.contains?(route, "/osint") -> "osint-dropdown"
      String.contains?(route, "/enterprise") -> "enterprise-dropdown"
      String.contains?(route, "/legal") -> "legal-dropdown"
      String.contains?(route, "/agents") -> "agents-dropdown"
      String.contains?(route, "/operations") || String.contains?(route, "/analytics") || String.contains?(route, "/system") -> "operations-dropdown"
      true -> "none"
    end
  end

  defp extract_icon(context) do
    case Regex.run(~r/Heroicons\.(\w+)/, context) do
      [_, icon] -> icon
      _ -> ""
    end
  end

  defp categorize_route(route) do
    cond do
      String.starts_with?(route, "/dashboard") -> :dashboard
      String.starts_with?(route, "/llm") -> :llm
      String.starts_with?(route, "/adapters") -> :storage
      String.starts_with?(route, "/osint") -> :osint
      String.starts_with?(route, "/enterprise") -> :enterprise
      String.starts_with?(route, "/legal") -> :legal
      String.starts_with?(route, "/agents") -> :agents
      String.starts_with?(route, "/analytics") || String.starts_with?(route, "/system") -> :operations
      true -> :other
    end
  end

  defp generate_summary(nav_routes, router_routes) do
    IO.puts("📊 SUMMARY")
    IO.puts("═══════════════════════════════════════════════════════════\n")
    IO.puts("Navigation Routes Found:  #{length(nav_routes)}")
    IO.puts("Router Routes Found:      #{length(router_routes)}")

    enabled = Enum.count(nav_routes, & &1.enabled)
    disabled = length(nav_routes) - enabled

    IO.puts("Enabled Routes:           #{enabled}")
    IO.puts("Commented/Disabled:       #{disabled}")

    IO.puts("\nRoutes by Category:")
    nav_routes
    |> Enum.group_by(& &1.category)
    |> Enum.sort()
    |> Enum.each(fn {category, routes} ->
      IO.puts("  #{category |> to_string() |> String.pad_trailing(15)}: #{length(routes)}")
    end)

    IO.puts("\n")
  end

  defp validate_routes(nav_routes, router_routes) do
    IO.puts("✓ VALIDATION")
    IO.puts("═══════════════════════════════════════════════════════════\n")

    router_paths = Enum.map(router_routes, fn {path, _type, _module} -> path end)

    # Check each navigation route
    {valid, invalid} = Enum.split_with(nav_routes, fn route ->
      Enum.any?(router_paths, &routes_match?(route.path, &1))
    end)

    IO.puts("✅ Valid Routes:   #{length(valid)}")
    IO.puts("❌ Invalid Routes: #{length(invalid)}")

    if length(invalid) > 0 do
      IO.puts("\nInvalid Routes (not found in router):")
      Enum.each(invalid, fn route ->
        status = if route.enabled, do: "ACTIVE", else: "COMMENTED"
        IO.puts("  ❌ #{route.path} [#{status}] - Line #{route.line_number}")
      end)
    end

    IO.puts("\n")
  end

  defp routes_match?(nav_route, router_route) do
    # Basic matching - handle parameter routes
    nav_base = String.replace(nav_route, ~r/:\w+/, ":param")
    router_base = String.replace(router_route, ~r/:\w+/, ":param")
    nav_base == router_base or nav_route == router_route
  end

  defp generate_route_inventory(nav_routes, router_routes) do
    IO.puts("📋 ROUTE INVENTORY BY DROPDOWN")
    IO.puts("═══════════════════════════════════════════════════════════\n")

    nav_routes
    |> Enum.group_by(& &1.dropdown)
    |> Enum.sort()
    |> Enum.each(fn {dropdown, routes} ->
      IO.puts("#{String.upcase(dropdown)}")
      IO.puts(String.duplicate("─", 60))

      routes
      |> Enum.sort_by(& &1.path)
      |> Enum.with_index(1)
      |> Enum.each(fn {route, idx} ->
        status = if route.enabled, do: "✅", else: "⚠️"
        router_status = if route_in_router?(route.path, router_routes), do: "✓", else: "✗"
        IO.puts("  #{idx}. #{status} #{router_status} #{route.path}")
        if route.label != "Unknown" and route.label != "" do
          IO.puts("      Label: #{route.label}")
        end
        if route.description != "" do
          IO.puts("      Desc:  #{route.description}")
        end
      end)

      IO.puts("")
    end)
  end

  defp route_in_router?(path, router_routes) do
    router_paths = Enum.map(router_routes, fn {p, _t, _m} -> p end)
    Enum.any?(router_paths, &routes_match?(path, &1))
  end
end

RouteValidator.run()