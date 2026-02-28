#!/usr/bin/env elixir

# Script to automatically integrate doctests into test files
# Usage: elixir scripts/integrate_doctests.exs [app_name]

defmodule DoctestIntegrator do
  @moduledoc """
  Automatically adds `doctest ModuleName` to test files that are missing it.

  This script:
  1. Finds all source files with doctest examples (iex>)
  2. Locates corresponding test files
  3. Adds `doctest ModuleName` if not present
  4. Creates test files if they don't exist
  """

  def run(args) do
    app_filter = List.first(args)

    IO.puts("=== DOCTEST INTEGRATION SCRIPT ===")
    IO.puts("Filter: #{app_filter || "all apps"}")
    IO.puts("")

    stats = %{
      scanned: 0,
      with_examples: 0,
      test_exists: 0,
      doctest_added: 0,
      test_created: 0,
      skipped: 0,
      errors: 0
    }

    stats =
      get_source_files(app_filter)
      |> Enum.reduce(stats, fn source_file, acc ->
        process_source_file(source_file, acc)
      end)

    print_summary(stats)
  end

  defp get_source_files(nil) do
    Path.wildcard("apps/*/lib/**/*.ex")
  end

  defp get_source_files(app_name) do
    Path.wildcard("apps/#{app_name}/lib/**/*.ex")
  end

  defp process_source_file(source_file, stats) do
    stats = Map.update!(stats, :scanned, &(&1 + 1))

    # Check if file has doctest examples
    content = File.read!(source_file)

    if not has_doctest_examples?(content) do
      Map.update!(stats, :skipped, &(&1 + 1))
    else
      process_file_with_examples(source_file, content, stats)
    end
  end

  defp process_file_with_examples(source_file, content, stats) do

    stats = Map.update!(stats, :with_examples, &(&1 + 1))

    # Extract module name
    module_name = extract_module_name(content)

    if not module_name do
      IO.puts("⚠️  Could not extract module name from #{source_file}")
      Map.update!(stats, :errors, &(&1 + 1))
    else
      process_module(source_file, module_name, stats)
    end
  end

  defp process_module(_source_file, module_name, stats) do
    # Find corresponding test file
    test_file = source_to_test_path(_source_file)

    if File.exists?(test_file) do
      stats = Map.update!(stats, :test_exists, &(&1 + 1))

      # Check if doctest already present
      test_content = File.read!(test_file)

      if has_doctest_declaration?(test_content, module_name) do
        # Already has doctest, skip
        stats
      else
        # Add doctest declaration
        case add_doctest_to_test(test_file, module_name, test_content) do
          :ok ->
            IO.puts("✅ Added doctest to #{test_file}")
            Map.update!(stats, :doctest_added, &(&1 + 1))
          {:error, reason} ->
            IO.puts("❌ Failed to add doctest to #{test_file}: #{reason}")
            Map.update!(stats, :errors, &(&1 + 1))
        end
      end
    else
      # Create test file with doctest
      case create_test_file(test_file, module_name) do
        :ok ->
          IO.puts("✨ Created test file #{test_file}")
          Map.update!(stats, :test_created, &(&1 + 1))
        {:error, reason} ->
          IO.puts("❌ Failed to create test file #{test_file}: #{reason}")
          Map.update!(stats, :errors, &(&1 + 1))
      end
    end
  end

  defp has_doctest_examples?(content) do
    String.contains?(content, "iex>")
  end

  defp extract_module_name(content) do
    case Regex.run(~r/defmodule\s+([\w\.]+)\s+do/, content) do
      [_, module_name] -> module_name
      _ -> nil
    end
  end

  defp source_to_test_path(source_path) do
    # apps/foo/lib/foo/bar/baz.ex -> apps/foo/test/foo/bar/baz_test.exs
    source_path
    |> String.replace("/lib/", "/test/")
    |> String.replace(~r/\.ex$/, "_test.exs")
  end

  defp has_doctest_declaration?(content, module_name) do
    String.contains?(content, "doctest #{module_name}")
  end

  defp add_doctest_to_test(test_file, module_name, content) do
    # Find the best place to insert doctest declaration
    # Typically after "use ExUnit.Case" or at the beginning after module declaration

    lines = String.split(content, "\n")

    {before, after_lines} =
      Enum.split_while(lines, fn line ->
        not (String.contains?(line, "use ExUnit.Case") or
             String.contains?(line, "use ExUnit.DataCase") or
             String.contains?(line, "use PrismaticWeb.ConnCase"))
      end)

    case after_lines do
      [use_line | rest] ->
        # Insert doctest after the use line
        new_lines = before ++ [use_line, "  doctest #{module_name}"] ++ rest
        new_content = Enum.join(new_lines, "\n")
        File.write(test_file, new_content)

      [] ->
        # No use line found, insert after module declaration
        {before_module, after_module} =
          Enum.split_while(lines, fn line ->
            not String.contains?(line, "defmodule")
          end)

        case after_module do
          [module_line | rest] ->
            new_lines = before_module ++ [module_line, "  doctest #{module_name}", ""] ++ rest
            new_content = Enum.join(new_lines, "\n")
            File.write(test_file, new_content)

          [] ->
            {:error, "Could not find insertion point"}
        end
    end
  end

  defp create_test_file(test_file, module_name) do
    # Extract test module name from path
    test_module = path_to_module(test_file)

    # Determine which test case to use based on app
    use_case = if String.contains?(test_file, "prismatic_web") do
      "use PrismaticWeb.ConnCase"
    else
      "use ExUnit.Case, async: true"
    end

    content = """
    defmodule #{test_module} do
      #{use_case}
      doctest #{module_name}

      # Add your tests here
    end
    """

    # Create directory if needed
    test_dir = Path.dirname(test_file)
    File.mkdir_p!(test_dir)

    File.write(test_file, content)
  end

  defp path_to_module(path) do
    # apps/foo/test/foo/bar/baz_test.exs -> Foo.Bar.BazTest
    path
    |> String.split("/")
    |> Enum.drop_while(&(&1 != "test"))
    |> Enum.drop(1)
    |> Enum.map(&Path.rootname(&1, ".exs"))
    |> Enum.map(&Macro.camelize/1)
    |> Enum.join(".")
  end

  defp print_summary(stats) do
    IO.puts("")
    IO.puts("=== SUMMARY ===")
    IO.puts("Scanned: #{stats.scanned} source files")
    IO.puts("With examples: #{stats.with_examples} files")
    IO.puts("Existing tests: #{stats.test_exists} files")
    IO.puts("Doctests added: #{stats.doctest_added} files")
    IO.puts("Tests created: #{stats.test_created} files")
    IO.puts("Skipped: #{stats.skipped} files")
    IO.puts("Errors: #{stats.errors} files")
    IO.puts("")
    IO.puts("Total modifications: #{stats.doctest_added + stats.test_created}")
  end
end

# Run the script
DoctestIntegrator.run(System.argv())
