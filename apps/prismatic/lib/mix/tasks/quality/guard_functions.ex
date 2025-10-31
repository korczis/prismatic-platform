defmodule Mix.Tasks.Quality.GuardFunctions do
  @moduledoc """
  Guard function analysis - detects function calls in guard clauses.

  ## Rationale

  Only Elixir Built-in Functions (BIFs) and a few special forms are allowed
  in guard clauses. Custom function calls will cause compilation failures.

  Common violations:
  - `Decimal.positive?(amount)` in guards (compilation failure)
  - Custom module function calls
  - Most Kernel functions that aren't whitelisted

  ## Safe Alternatives

  - Move complex logic to function body
  - Use pattern matching instead of guards
  - Extract guard-safe comparisons to separate clauses

  ## Usage

      mix quality.guard_functions
      mix quality.guard_functions --count-only
      mix quality.guard_functions --fix

  ## Allowed Guard Functions (BIFs)

  - Type checks: is_atom, is_binary, is_integer, is_map, etc.
  - Comparisons: ==, !=, <, >, <=, >=, ===, !==
  - Boolean: and, or, not
  - Arithmetic: +, -, *, /
  - Size: byte_size, tuple_size, map_size, length
  - Element access: elem, hd, tl
  - Other: abs, ceil, floor, round, trunc, div, rem
  """

  use Mix.Task

  @shortdoc "Detect function calls in guards"

  # Known problematic patterns
  @forbidden_guard_patterns [
    ~r/when\s+.*Decimal\./,
    ~r/when\s+.*String\./,
    ~r/when\s+.*Enum\./,
    ~r/when\s+.*Map\./,
    ~r/when\s+.*List\./,
    ~r/when\s+.*Regex\./
  ]

  @impl Mix.Task
  def run(args) do
    count_only = "--count-only" in args
    fix_mode = "--fix" in args

    unless count_only do
      Mix.shell().info("🔍 Scanning for function calls in guards...\n")
    end

    violations = scan_for_violations()

    if count_only do
      if Enum.empty?(violations) do
        :ok
      else
        {:error, length(violations)}
      end
    else
      if Enum.empty?(violations) do
        Mix.shell().info("✅ No guard function violations found")
        :ok
      else
        print_violations(violations)

        if fix_mode do
          suggest_fixes(violations)
        end

        Mix.raise("Found #{length(violations)} guard function violations")
      end
    end
  end

  defp scan_for_violations do
    elixir_files = Path.wildcard("**/*.{ex,exs}", match_dot: false)

    Enum.flat_map(elixir_files, fn file ->
      file
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        has_when = String.contains?(line, "when")

        has_when and
          Enum.any?(@forbidden_guard_patterns, fn pattern ->
            Regex.match?(pattern, line)
          end)
      end)
      |> Enum.map(fn {line, line_num} ->
        pattern =
          Enum.find(@forbidden_guard_patterns, fn p ->
            Regex.match?(p, line)
          end)

        %{
          file: file,
          line: line_num,
          content: String.trim(line),
          pattern: pattern
        }
      end)
    end)
  end

  defp print_violations(violations) do
    Mix.shell().error("❌ Guard function violations found:\n")

    violations
    |> Enum.group_by(& &1.file)
    |> Enum.each(fn {file, file_violations} ->
      Mix.shell().error("📁 #{file}")

      Enum.each(file_violations, fn violation ->
        Mix.shell().error("   Line #{violation.line}: #{violation.content}")
      end)

      Mix.shell().error("")
    end)

    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("Total violations: #{length(violations)}")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp suggest_fixes(_violations) do
    Mix.shell().info("💡 Suggested Fixes:\n")

    Mix.shell().info("""
    1. Move logic to function body:

       # ❌ WRONG - Function call in guard
       def process(amount) when Decimal.positive?(amount) do
         # This will NOT compile
       end

       # ✅ CORRECT - Logic in function body
       def process(amount) do
         if Decimal.positive?(amount) do
           # implementation
         else
           {:error, :invalid_amount}
         end
       end

    2. Use pattern matching:

       # ❌ WRONG - Function call in guard
       def process(%Decimal{} = amount) when Decimal.positive?(amount) do
         # This will NOT compile
       end

       # ✅ CORRECT - Pattern match on structure
       def process(%Decimal{sign: 1} = amount) do
         # implementation for positive
       end
       def process(%Decimal{sign: -1}), do: {:error, :negative_amount}

    3. Extract to separate clauses:

       # ❌ WRONG - Complex guard logic
       def validate(data) when is_map(data) and Map.has_key?(data, :email) do
         # Complex guard
       end

       # ✅ CORRECT - Simple guards + pattern match
       def validate(%{email: _email} = data) when is_map(data) do
         # Implementation
       end
       def validate(_), do: {:error, :invalid_data}

    4. Use guard-safe alternatives:

       # Only these are allowed in guards:
       # - Type checks: is_atom, is_binary, is_integer, is_map, etc.
       # - Comparisons: ==, !=, <, >, <=, >=
       # - Boolean: and, or, not
       # - Arithmetic: +, -, *, /
       # - Size: byte_size, tuple_size, map_size, length
    """)

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end
end
