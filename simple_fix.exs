#!/usr/bin/env elixir

# Simple fix for the malformed SVG line
file_path = "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/lib/prismatic_web/live/adapter_live.ex"

# Read all lines
lines = File.read!(file_path) |> String.split("\n")

# Find the lines around the problematic SVG and replace them
fixed_lines = Enum.with_index(lines, 1)
|> Enum.map(fn {line, line_num} ->
  cond do
    # Find the SVG opening line (around line 378)
    String.contains?(line, "]} fill=\"currentColor\" viewBox=\"0 0 20 20\">") ->
      line
    
    # Replace the malformed line that comes right after
    line_num == 379 and String.starts_with?(line, "[Omitted") ->
      # Replace with the case statement for different adapter types
      """
                            <%= case adapter.type do %>
                              <% "ets" -> %>
                                <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
                              <% "ecto" -> %>
                                <path d="M3 12v3c0 1.657 3.134 3 7 3s7-1.343 7-3v-3c0 1.657-3.134 3-7 3s-7-1.343-7-3z"/>
                                <path d="M3 7v3c0 1.657 3.134 3 7 3s7-1.343 7-3V7c0 1.657-3.134 3-7 3S3 8.657 3 7z"/>
                                <path d="M17 5c0 1.657-3.134 3-7 3S3 6.657 3 5s3.134-3 7-3 7 1.343 7 3z"/>
                              <% "meilisearch" -> %>
                                <path fill-rule="evenodd" d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z" clip-rule="evenodd"/>
                              <% "kuzudb" -> %>
                                <path d="M2 10a8 8 0 018-8v8h8a8 8 0 11-16 0z"/>
                                <path d="M12 2.252A8.014 8.014 0 0117.748 8H12V2.252z"/>
                              <% "redis" -> %>
                                <path fill-rule="evenodd" d="M3 17a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1v-2zM3.293 7.707A1 1 0 014 7h12a1 1 0 01.707.293l2 2a1 1 0 010 1.414l-2 2A1 1 0 0116 13H4a1 1 0 01-.707-.293l-2-2a1 1 0 010-1.414l2-2z" clip-rule="evenodd"/>
                              <% _ -> %>
                                <path fill-rule="evenodd" d="M3 5a2 2 0 012-2h10a2 2 0 012 2v8a2 2 0 01-2 2h-2.22l.123.489.804.804A1 1 0 0113 18H7a1 1 0 01-.707-1.707l.804-.804L7.22 15H5a2 2 0 01-2-2V5zm5.771 7H5V5h10v7H8.771z" clip-rule="evenodd"/>
                            <% end %>"""
    
    true -> line
  end
end)
|> Enum.join("\n")

# Write back
File.write!(file_path, fixed_lines)

IO.puts "Fixed the malformed SVG line!"
IO.puts "Replaced [Omitted long matching line] with proper adapter-specific SVG paths"
