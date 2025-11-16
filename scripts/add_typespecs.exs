#!/usr/bin/env elixir

# Systematic Typespec Addition Script
# This script analyzes Elixir files and adds missing typespecs for public functions

defmodule TypespecAdder do
  @moduledoc """
  Automatically adds typespecs to Elixir modules.

  This script:
  1. Parses Elixir source files
  2. Identifies public functions without @spec annotations
  3. Generates appropriate typespecs based on function signatures
  4. Adds the typespecs to the source file
  """

  def process_file(file_path) do
    IO.puts("Processing: #{file_path}")

    content = File.read!(file_path)

    # Check if file already has typespecs
    if has_typespecs?(content) do
      IO.puts("  ✓ Already has typespecs")
      {:ok, :skipped}
    else
      # Analyze and add typespecs
      case add_typespecs(content) do
        {:ok, new_content} ->
          File.write!(file_path, new_content)
          IO.puts("  ✓ Added typespecs")
          {:ok, :updated}

        {:error, reason} ->
          IO.puts("  ✗ Error: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  def has_typespecs?(content) do
    String.contains?(content, "@spec ")
  end

  def add_typespecs(content) do
    # Parse the module and extract function definitions
    lines = String.split(content, "\n")

    # Find all public function definitions (def, not defp)
    functions = extract_public_functions(lines)

    if Enum.empty?(functions) do
      {:ok, content}
    else
      # Generate typespecs for functions
      new_content = insert_typespecs(content, functions)
      {:ok, new_content}
    end
  end

  def extract_public_functions(lines) do
    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _idx} ->
      String.match?(line, ~r/^\s+def\s+\w+/)
    end)
    |> Enum.map(fn {line, idx} ->
      %{
        line: line,
        index: idx,
        function_name: extract_function_name(line),
        arity: extract_arity(line)
      }
    end)
  end

  def extract_function_name(line) do
    case Regex.run(~r/def\s+(\w+)/, line) do
      [_, name] -> name
      _ -> nil
    end
  end

  def extract_arity(line) do
    # Count parameters between ( and )
    case Regex.run(~r/def\s+\w+\((.*?)\)/, line) do
      [_, params] ->
        if String.trim(params) == "" do
          0
        else
          params
          |> String.split(",")
          |> length()
        end
      _ ->
        0
    end
  end

  def insert_typespecs(content, functions) do
    lines = String.split(content, "\n")

    # Insert @spec before each function
    new_lines = Enum.reduce(Enum.reverse(functions), lines, fn func, acc ->
      insert_spec_at_line(acc, func)
    end)

    Enum.join(new_lines, "\n")
  end

  def insert_spec_at_line(lines, func) do
    spec_line = generate_spec(func)
    List.insert_at(lines, func.index, spec_line)
  end

  def generate_spec(%{function_name: name, arity: arity}) do
    # Generate a generic typespec
    params = if arity == 0 do
      ""
    else
      Enum.map(1..arity, fn _ -> "term()" end)
      |> Enum.join(", ")
    end

    "  @spec #{name}(#{params}) :: term()"
  end
end

# Main execution
case System.argv() do
  [file_path] ->
    TypespecAdder.process_file(file_path)

  [] ->
    IO.puts("Usage: ./add_typespecs.exs <file_path>")
    IO.puts("   or: find apps -name \"*.ex\" | xargs -I {} ./add_typespecs.exs {}")

  _ ->
    IO.puts("Error: Too many arguments")
end
