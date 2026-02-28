#!/usr/bin/env elixir

# Parse dropdown structures from navigation.ex to extract ALL routes

defmodule NavigationParser do
  @navigation_file "apps/prismatic_web/lib/prismatic_web/components/navigation.ex"

  def run do
    case File.read(@navigation_file) do
      {:ok, content} ->
        parse_dropdowns(content)
      {:error, reason} ->
        IO.puts("Error: #{inspect(reason)}")
    end
  end

  defp parse_dropdowns(content) do
    # Extract all nav_dropdown blocks
    dropdown_pattern = ~r/<\.nav_dropdown\s+id="([^"]+)"[^>]*items=\{(\[[^\]]*\])\}/s

    # This is a simplified approach - let's manually extract the structure
    # Since Elixir code is complex to parse programmatically, let's extract line by line

    lines = String.split(content, "\n")

    dropdowns = extract_dropdown_structures(lines)

    IO.puts("Found #{length(dropdowns)} dropdowns:\n")

    Enum.each(dropdowns, fn {id, label, routes} ->
      IO.puts("#{id} - #{label}")
      IO.puts("  Routes: #{length(routes)}")
      Enum.each(routes, fn {href, label, desc} ->
        IO.puts("    - #{href} | #{label} | #{desc}")
      end)
      IO.puts("")
    end)

    # Count total routes
    total = dropdowns
    |> Enum.flat_map(fn {_id, _label, routes} -> routes end)
    |> Enum.uniq_by(fn {href, _, _} -> href end)
    |> length()

    IO.puts("\nTotal unique routes: #{total}")
  end

  defp extract_dropdown_structures(lines) do
    lines
    |> Enum.with_index()
    |> Enum.reduce([], fn {line, idx}, acc ->
      if String.contains?(line, "nav_dropdown") and String.contains?(line, "id=") do
        # Extract dropdown ID
        [_, id] = Regex.run(~r/id="([^"]+)"/, line)

        # Extract label (look ahead a few lines)
        label = extract_label(lines, idx)

        # Extract items from subsequent lines
        routes = extract_routes(lines, idx)

        acc ++ [{id, label, routes}]
      else
        acc
      end
    end)
  end

  defp extract_label(lines, start_idx) do
    lines
    |> Enum.slice(start_idx, 5)
    |> Enum.find_value("Unknown", fn line ->
      case Regex.run(~r/label="([^"]+)"/, line) do
        [_, label] -> label
        _ -> nil
      end
    end)
  end

  defp extract_routes(lines, start_idx) do
    # Find the items block
    lines
    |> Enum.slice(start_idx, 50)  # Look ahead up to 50 lines
    |> Enum.chunk_by(&String.contains?(&1, "items={["))
    |> List.flatten()
    |> Enum.filter(&String.contains?(&1, "href:"))
    |> Enum.map(fn line ->
      href = case Regex.run(~r/href:\s*"([^"]+)"/, line) do
        [_, h] -> h
        _ -> ""
      end

      label = case Regex.run(~r/label:\s*"([^"]+)"/, line) do
        [_, l] -> l
        _ -> ""
      end

      desc = case Regex.run(~r/description:\s*"([^"]+)"/, line) do
        [_, d] -> d
        _ -> ""
      end

      {href, label, desc}
    end)
    |> Enum.filter(fn {href, _, _} -> href != "" end)
  end
end

NavigationParser.run()