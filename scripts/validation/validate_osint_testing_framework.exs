#!/usr/bin/env elixir

# Simple syntax validation for OSINT testing framework
# This script validates the syntax of our testing modules without requiring compilation

defmodule SyntaxValidator do
  @moduledoc """
  Validates syntax of OSINT testing framework modules.
  """

  def validate_file(file_path) do
    try do
      case File.read(file_path) do
        {:ok, content} ->
          case Code.string_to_quoted(content, file: file_path) do
            {:ok, _ast} ->
              {:ok, "Syntax valid"}
            {:error, {line, error, token}} ->
              {:error, "Syntax error at line #{line}: #{error} #{token}"}
            {:error, reason} ->
              {:error, "Parse error: #{inspect(reason)}"}
          end
        {:error, reason} ->
          {:error, "File read error: #{inspect(reason)}"}
      end
    rescue
      error ->
        {:error, "Exception: #{Exception.message(error)}"}
    end
  end

  def validate_all_files do
    files_to_validate = [
      "apps/prismatic_osint_core/lib/prismatic_osint_core/testing_framework.ex",
      "apps/prismatic_osint_core/lib/prismatic_osint_core/contract_validator.ex",
      "apps/prismatic_osint_core/lib/prismatic_osint_core/performance_benchmarker.ex",
      "apps/prismatic_osint_core/lib/mix/tasks/osint.test.ex",
      "apps/prismatic_osint_core/test/prismatic_osint_core/comprehensive_testing_suite_test.exs",
      "apps/prismatic_osint_core/test/support/osint_testing_fixtures.exs",
      "apps/prismatic_osint_core/test/support/osint_test_helpers.exs"
    ]

    results = Enum.map(files_to_validate, fn file ->
      case validate_file(file) do
        {:ok, message} ->
          IO.puts("✅ #{file}: #{message}")
          {file, :ok}
        {:error, message} ->
          IO.puts("❌ #{file}: #{message}")
          {file, :error, message}
      end
    end)

    # Summary
    successful = Enum.count(results, fn
      {_file, :ok} -> true
      _ -> false
    end)

    total = length(results)

    IO.puts("\n📊 VALIDATION SUMMARY")
    IO.puts("Total files: #{total}")
    IO.puts("Valid syntax: #{successful}")
    IO.puts("Errors: #{total - successful}")

    if successful == total do
      IO.puts("\n🎉 ALL TESTING FRAMEWORK FILES HAVE VALID SYNTAX!")
    else
      IO.puts("\n⚠️  Some files have syntax errors that need to be fixed.")

      errors = Enum.filter(results, fn
        {_file, :error, _message} -> true
        _ -> false
      end)

      IO.puts("\nErrors found:")
      Enum.each(errors, fn {file, :error, message} ->
        IO.puts("  - #{file}: #{message}")
      end)
    end

    successful == total
  end
end

# Run validation
if SyntaxValidator.validate_all_files() do
  System.halt(0)
else
  System.halt(1)
end