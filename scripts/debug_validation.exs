#!/usr/bin/env elixir

content = File.read!("apps/prismatic/lib/prismatic/session_context.ex")
lines = String.split(content, "\n")

# Find "create" function
Enum.with_index(lines)
|> Enum.each(fn {line, idx} ->
  if Regex.match?(~r/^\s+def\s+create\(/, line) do
    IO.puts("\n=== Found 'create' function at line #{idx + 1} ===")
    IO.puts("Line content: #{line}")

    # Check previous 15 lines for @doc
    previous_lines = Enum.slice(lines, max(0, idx - 15)..(idx - 1))
    IO.puts("\n--- Previous 15 lines ---")
    Enum.with_index(previous_lines, max(0, idx - 15))
    |> Enum.each(fn {prev_line, prev_idx} ->
      has_doc = String.contains?(prev_line, "@doc")
      marker = if has_doc, do: " <-- HAS @doc", else: ""
      IO.puts("#{prev_idx + 1}: #{prev_line}#{marker}")
    end)
  end
end)
