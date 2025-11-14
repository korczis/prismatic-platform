#!/usr/bin/env elixir

# Automated Controller Typespec Generator
# Adds comprehensive @spec annotations to Phoenix Controller modules

defmodule ControllerTypespecGenerator do
  @moduledoc """
  Automated generator for adding comprehensive typespecs to Phoenix Controller modules.
  """

  # Standard Phoenix Controller action signatures
  @controller_specs %{
    "index" => """
      @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "show" => """
      @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "create" => """
      @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "update" => """
      @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "delete" => """
      @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "edit" => """
      @spec edit(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """,
    "new" => """
      @spec new(Plug.Conn.t(), map()) :: Plug.Conn.t()
    """
  }

  def process_file(file_path) do
    content = File.read!(file_path)

    # Skip if already has substantial typespecs
    if String.contains?(content, "@spec") and count_specs(content) > 2 do
      IO.puts("⏭️  Skipping #{Path.basename(file_path)} (already has typespecs)")
      :skip
    else
      new_content = add_typespecs(content)

      if new_content != content do
        File.write!(file_path, new_content)
        specs_added = count_specs(new_content) - count_specs(content)
        IO.puts("✅ Added #{specs_added} typespecs to #{Path.basename(file_path)}")
        {specs_added, file_path}
      else
        IO.puts("⏭️  No changes needed for #{Path.basename(file_path)}")
        :unchanged
      end
    end
  rescue
    error ->
      IO.puts("❌ Error processing #{Path.basename(file_path)}: #{inspect(error)}")
      :error
  end

  defp count_specs(content) do
    content
    |> String.split("\n")
    |> Enum.count(&String.starts_with?(String.trim(&1), "@spec"))
  end

  defp add_typespecs(content) do
    content
    |> add_action_typespecs()
    |> add_custom_function_typespecs()
  end

  defp add_action_typespecs(content) do
    Enum.reduce(@controller_specs, content, fn {action_name, spec}, acc ->
      add_spec_before_action(acc, action_name, spec)
    end)
  end

  defp add_spec_before_action(content, action_name, spec) do
    # Pattern: def action_name(conn, params)
    pattern = ~r/(  def #{action_name}\(conn, )/m

    if Regex.match?(pattern, content) and not has_spec_for?(content, action_name) do
      Regex.replace(pattern, content, "#{String.trim(spec)}\n\\1", global: false)
    else
      content
    end
  end

  defp has_spec_for?(content, action_name) do
    pattern = ~r/@spec #{action_name}\(/
    Regex.match?(pattern, content)
  end

  defp add_custom_function_typespecs(content) do
    # Add specs for common helper patterns
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index()
    |> Enum.reduce([], fn {line, idx}, acc ->
      cond do
        # Private function that returns conn
        String.match?(line, ~r/^  defp \w+\(conn,/) and not has_spec_at_index?(lines, idx) ->
          [line, "  @spec #{extract_func_name(line)}(Plug.Conn.t(), map()) :: Plug.Conn.t()" | acc]

        # Public render functions
        String.match?(line, ~r/^  def render\(/) and not has_spec_at_index?(lines, idx) ->
          [line, "  @spec render(Plug.Conn.t(), String.t(), map()) :: Plug.Conn.t()" | acc]

        true ->
          [line | acc]
      end
    end)
    |> Enum.reverse()
    |> Enum.join("\n")
  end

  defp has_spec_at_index?(lines, idx) do
    if idx > 0 do
      prev_line = Enum.at(lines, idx - 1, "")
      String.contains?(prev_line, "@spec")
    else
      false
    end
  end

  defp extract_func_name(line) do
    case Regex.run(~r/def[p]? (\w+)\(/, line) do
      [_, name] -> name
      _ -> "unknown"
    end
  end
end

# Main execution
IO.puts("🚀 Automated Controller Typespec Generator")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("")

# Get all Controller files
controller_files =
  Path.wildcard("apps/*/lib/**/*_controller.ex")
  |> Enum.sort()

IO.puts("📊 Found #{length(controller_files)} Controller files")
IO.puts("")

# Process files
results = Enum.map(controller_files, &ControllerTypespecGenerator.process_file/1)

# Summary
modified_results = Enum.filter(results, fn
  {_count, _path} -> true
  _ -> false
end)

modified = length(modified_results)
skipped = Enum.count(results, &(&1 == :skip))
unchanged = Enum.count(results, &(&1 == :unchanged))
errors = Enum.count(results, &(&1 == :error))

total_specs = modified_results
  |> Enum.map(fn {count, _} -> count end)
  |> Enum.sum()

IO.puts("")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("📊 SUMMARY")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("✅ Files modified: #{modified}")
IO.puts("⏭️  Files skipped: #{skipped}")
IO.puts("⏭️  Files unchanged: #{unchanged}")
IO.puts("❌ Files with errors: #{errors}")
IO.puts("📝 Total typespecs added: #{total_specs}")
IO.puts("")
IO.puts("🎯 Estimated violation reduction: #{total_specs * 4} violations")
IO.puts("")
