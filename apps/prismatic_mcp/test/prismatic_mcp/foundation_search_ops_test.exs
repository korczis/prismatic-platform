defmodule Prismatic.MCP.FoundationSearchOpsTest do
  @moduledoc """
  Comprehensive test suite for Foundation 16-17 search operations tools.

  Tests search.glob and search.grep with focus on:
  - Pattern matching and search algorithms
  - Performance with large file sets
  - Security validation for patterns and paths
  - Various file types and content formats
  - Integration with existing infrastructure
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureLog

  alias Prismatic.MCP.Foundation
  alias Prismatic.MCP.PathGuard

  @moduletag :foundation_search_ops

  # Test configuration
  @test_root "tmp/foundation_search_ops_test"
  @max_search_results 1000
  @performance_file_count 1000

  setup_all do
    # Global test setup
    Application.put_env(:prismatic_mcp, :test_mode, true)
    Application.put_env(:prismatic_mcp, :max_search_results, @max_search_results)

    on_exit(fn ->
      Application.delete_env(:prismatic_mcp, :test_mode)
      Application.delete_env(:prismatic_mcp, :max_search_results)
    end)

    :ok
  end

  setup do
    # Clean test directory
    if File.exists?(@test_root), do: File.rm_rf!(@test_root)
    File.mkdir_p!(@test_root)

    # Create comprehensive test file structure
    test_structure = create_test_file_structure()

    on_exit(fn ->
      if File.exists?(@test_root), do: File.rm_rf!(@test_root)
    end)

    %{test_structure: test_structure}
  end

  describe "search.glob (Foundation 16)" do
    test "finds files with simple glob patterns", %{test_structure: structure} do
      # Test basic extension matching
      assert {:ok, result} =
               Foundation.search_glob(%{
                 "pattern" => "*.ex",
                 "base_path" => @test_root
               })

      files = result.files
      # We create several .ex files
      assert length(files) >= 3
      assert Enum.all?(files, &String.ends_with?(&1, ".ex"))
      assert result.total_found == length(files)
      assert result.pattern == "*.ex"
      assert result.base_path == Path.expand(@test_root)

      # Verify timestamp format
      assert {:ok, _} = DateTime.from_iso8601(result.timestamp)
    end

    test "finds files with recursive glob patterns" do
      # Test recursive search
      assert {:ok, result} =
               Foundation.search_glob(%{
                 "pattern" => "**/*.ex",
                 "base_path" => @test_root
               })

      files = result.files
      # Including files in subdirectories
      assert length(files) >= 4

      # Should include nested files
      nested_files = Enum.filter(files, &String.contains?(&1, "/"))
      assert length(nested_files) > 0

      # All should be .ex files
      assert Enum.all?(files, &String.ends_with?(&1, ".ex"))
    end

    test "finds files with complex glob patterns" do
      patterns_and_expectations = [
        {"test*.{ex,exs}",
         fn files ->
           Enum.all?(
             files,
             &(String.starts_with?(&1, "test") and String.match?(&1, ~r/\.(ex|exs)$/))
           )
         end},
        {"**/test_*.ex",
         fn files ->
           Enum.all?(files, &(String.contains?(&1, "test_") and String.ends_with?(&1, ".ex")))
         end},
        {"lib/**/*.ex",
         fn files ->
           Enum.all?(files, &(String.starts_with?(&1, "lib/") and String.ends_with?(&1, ".ex")))
         end},
        {"**/*config*", fn files -> Enum.all?(files, &String.contains?(&1, "config")) end}
      ]

      for {pattern, validator} <- patterns_and_expectations do
        assert {:ok, result} =
                 Foundation.search_glob(%{
                   "pattern" => pattern,
                   "base_path" => @test_root
                 })

        if length(result.files) > 0 do
          assert validator.(result.files), "Pattern #{pattern} failed validation"
        end
      end
    end

    test "respects limit parameter" do
      # Create many files
      for i <- 1..50 do
        File.write!(Path.join(@test_root, "file_#{i}.txt"), "content #{i}")
      end

      assert {:ok, result} =
               Foundation.search_glob(%{
                 "pattern" => "*.txt",
                 "base_path" => @test_root,
                 "limit" => 10
               })

      assert length(result.files) <= 10
      assert result.limit == 10
      assert result.total_found == length(result.files)
    end

    test "handles different base paths" do
      subdirs = ["subdir1", "subdir2", "nested/deep"]

      for subdir <- subdirs do
        full_subdir = Path.join(@test_root, subdir)
        File.mkdir_p!(full_subdir)
        File.write!(Path.join(full_subdir, "test.ex"), "# Test file in #{subdir}")

        assert {:ok, result} =
                 Foundation.search_glob(%{
                   "pattern" => "*.ex",
                   "base_path" => full_subdir
                 })

        assert length(result.files) >= 1
        assert Enum.all?(result.files, &String.ends_with?(&1, ".ex"))
      end
    end

    test "validates glob pattern security" do
      dangerous_patterns = [
        "../../../*",
        "../../etc/*",
        "/etc/*",
        "~/*",
        "*/../../*",
        "../*/secret*"
      ]

      for pattern <- dangerous_patterns do
        assert {:error, message} =
                 Foundation.search_glob(%{
                   "pattern" => pattern,
                   "base_path" => @test_root
                 })

        assert message =~ "Glob search failed" or message =~ "Path validation failed"
      end
    end

    test "validates base path security" do
      dangerous_base_paths = [
        "/etc",
        "/tmp/../etc",
        "~/.ssh",
        "/proc",
        "../../../sensitive"
      ]

      for base_path <- dangerous_base_paths do
        assert {:error, message} =
                 Foundation.search_glob(%{
                   "pattern" => "*",
                   "base_path" => base_path
                 })

        assert message =~ "Glob search failed" or message =~ "Path validation failed"
      end
    end

    test "handles empty results gracefully" do
      assert {:ok, result} =
               Foundation.search_glob(%{
                 "pattern" => "*.nonexistent",
                 "base_path" => @test_root
               })

      assert result.files == []
      assert result.total_found == 0
      assert result.pattern == "*.nonexistent"
    end

    test "performance with large number of files" do
      # Create many files for performance testing
      performance_dir = Path.join(@test_root, "performance")
      File.mkdir_p!(performance_dir)

      for i <- 1..@performance_file_count do
        ext =
          case rem(i, 4) do
            0 -> ".ex"
            1 -> ".exs"
            2 -> ".txt"
            _ -> ".md"
          end

        File.write!(Path.join(performance_dir, "file_#{i}#{ext}"), "content #{i}")
      end

      {duration_microseconds, {:ok, result}} =
        :timer.tc(fn ->
          Foundation.search_glob(%{
            "pattern" => "*.ex",
            "base_path" => performance_dir,
            "limit" => 100
          })
        end)

      # Should complete within reasonable time (< 5 seconds)
      assert duration_microseconds < 5_000_000

      # Should find reasonable number of .ex files
      assert length(result.files) > 0
      assert length(result.files) <= 100
      assert Enum.all?(result.files, &String.ends_with?(&1, ".ex"))
    end

    property "glob patterns work correctly with various inputs" do
      check all(
              extension <- member_of(["ex", "exs", "txt", "md", "json"]),
              prefix <- string(:alphanumeric, min_length: 1, max_length: 10)
            ) do
        # Create test file
        filename = "#{prefix}.#{extension}"
        file_path = Path.join(@test_root, filename)
        File.write!(file_path, "test content")

        # Test glob pattern
        pattern = "#{prefix}.*"

        assert {:ok, result} =
                 Foundation.search_glob(%{
                   "pattern" => pattern,
                   "base_path" => @test_root
                 })

        assert filename in result.files

        # Cleanup
        File.rm(file_path)
      end
    end
  end

  describe "search.grep (Foundation 17)" do
    test "finds simple text patterns", %{test_structure: structure} do
      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "defmodule",
                 "paths" => [structure.lib_dir],
                 "file_pattern" => "*.ex"
               })

      matches = result.matches
      # Multiple modules defined
      assert length(matches) >= 2

      # Verify match structure
      first_match = List.first(matches)
      assert Map.has_key?(first_match, :file)
      assert Map.has_key?(first_match, :line)
      assert Map.has_key?(first_match, :matches)
      assert is_list(first_match.matches)

      # Verify response structure
      assert result.pattern == "defmodule"
      assert result.case_sensitive == true
      assert is_integer(result.total_matches)
      assert result.total_matches == length(matches)
      assert {:ok, _} = DateTime.from_iso8601(result.timestamp)
    end

    test "respects case sensitivity" do
      test_file = create_grep_test_file("Case sensitivity TEST\ntest case\nTEST case")

      # Case sensitive search
      assert {:ok, result_sensitive} =
               Foundation.search_grep(%{
                 "pattern" => "TEST",
                 "paths" => [test_file],
                 "case_sensitive" => true
               })

      # Case insensitive search
      assert {:ok, result_insensitive} =
               Foundation.search_grep(%{
                 "pattern" => "TEST",
                 "paths" => [test_file],
                 "case_sensitive" => false
               })

      assert result_sensitive.total_matches < result_insensitive.total_matches
      # All three lines should match
      assert result_insensitive.total_matches >= 3
    end

    test "supports regex patterns" do
      test_file =
        create_grep_test_file("""
        def function_one do
        def function_two do
        def another_method do
        def helper_function do
        """)

      # Test regex pattern for function names
      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "def \\w+_function",
                 "paths" => [test_file],
                 "case_sensitive" => true
               })

      # function_one and helper_function
      assert result.total_matches == 2

      # Verify regex matches
      for match <- result.matches do
        assert String.match?(match.line, ~r/def \w+_function/)
      end
    end

    test "includes line numbers when requested" do
      test_file =
        create_grep_test_file("""
        line 1: no match
        line 2: pattern here
        line 3: no match
        line 4: pattern here too
        """)

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "pattern",
                 "paths" => [test_file],
                 "include_line_numbers" => true
               })

      assert result.total_matches == 2

      for match <- result.matches do
        assert Map.has_key?(match, :line_number)
        assert is_integer(match.line_number)
        assert match.line_number > 0
      end

      # Verify correct line numbers
      line_numbers = Enum.map(result.matches, & &1.line_number) |> Enum.sort()
      assert line_numbers == [2, 4]
    end

    test "excludes line numbers when not requested" do
      test_file = create_grep_test_file("pattern match\nanother pattern\n")

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "pattern",
                 "paths" => [test_file],
                 "include_line_numbers" => false
               })

      for match <- result.matches do
        refute Map.has_key?(match, :line_number)
      end
    end

    test "respects max_matches limit" do
      # Create file with many matches
      content = for i <- 1..100, do: "match #{i}: target pattern\n"
      test_file = create_grep_test_file(Enum.join(content, ""))

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "target pattern",
                 "paths" => [test_file],
                 "max_matches" => 10
               })

      assert length(result.matches) <= 10
      assert result.max_matches == 10
    end

    test "searches multiple paths" do
      # Create multiple test files
      file1 = create_grep_test_file("file1: target content")
      file2 = create_grep_test_file("file2: target content")
      file3 = create_grep_test_file("file3: no match here")

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "target",
                 "paths" => [file1, file2, file3]
               })

      assert result.total_matches == 2

      # Should find matches in both file1 and file2
      files_with_matches = Enum.map(result.matches, & &1.file) |> Enum.uniq() |> Enum.sort()
      expected_files = [file1, file2] |> Enum.sort()
      assert files_with_matches == expected_files
    end

    test "searches directories recursively" do
      # Directory search with file pattern
      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "module",
                 "paths" => [@test_root],
                 "file_pattern" => "**/*.ex"
               })

      assert result.total_matches >= 1
      assert result.files_searched >= 1

      # All matches should be from .ex files
      for match <- result.matches do
        assert String.ends_with?(match.file, ".ex")
      end
    end

    test "handles empty search results" do
      test_file = create_grep_test_file("no matches here")

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "nonexistent_pattern",
                 "paths" => [test_file]
               })

      assert result.matches == []
      assert result.total_matches == 0
      assert result.files_searched == 1
    end

    test "validates regex patterns" do
      test_file = create_grep_test_file("test content")

      invalid_regexes = [
        "[invalid",
        "*invalid",
        "+invalid",
        "(?invalid)",
        "\\k<invalid>"
      ]

      for invalid_regex <- invalid_regexes do
        assert {:error, message} =
                 Foundation.search_grep(%{
                   "pattern" => invalid_regex,
                   "paths" => [test_file]
                 })

        assert message =~ "Invalid regex"
      end
    end

    test "validates path security" do
      dangerous_paths = [
        "/etc/passwd",
        "/tmp/../etc/shadow",
        "~/.ssh/id_rsa",
        "/proc/version",
        "../../../sensitive"
      ]

      for path <- dangerous_paths do
        assert {:error, message} =
                 Foundation.search_grep(%{
                   "pattern" => "anything",
                   "paths" => [path]
                 })

        assert message =~ "Grep search failed" or message =~ "Path validation failed"
      end
    end

    test "handles binary files gracefully" do
      # Create a binary file
      binary_file = Path.join(@test_root, "binary_test.bin")
      binary_content = for _i <- 1..1000, into: <<>>, do: <<:rand.uniform(256) - 1>>
      File.write!(binary_file, binary_content)

      # Should handle binary files without crashing
      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "test",
                 "paths" => [binary_file]
               })

      # May or may not find matches, but should not crash
      assert is_integer(result.total_matches)
    end

    test "performance with large files" do
      # Create large file with many lines
      large_content =
        for i <- 1..50_000 do
          case rem(i, 100) do
            0 -> "Line #{i}: target pattern for search\n"
            _ -> "Line #{i}: random content here\n"
          end
        end

      large_file = Path.join(@test_root, "large_grep_test.txt")
      File.write!(large_file, Enum.join(large_content, ""))

      {duration_microseconds, {:ok, result}} =
        :timer.tc(fn ->
          Foundation.search_grep(%{
            "pattern" => "target pattern",
            "paths" => [large_file],
            "max_matches" => 100
          })
        end)

      # Should complete within reasonable time (< 10 seconds)
      assert duration_microseconds < 10_000_000

      # Should find expected matches
      # Limited by max_matches
      assert result.total_matches >= 100
      assert length(result.matches) <= 100
    end

    test "handles concurrent searches safely" do
      test_files =
        for i <- 1..10 do
          create_grep_test_file("File #{i}: concurrent search pattern")
        end

      # Launch concurrent searches
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Foundation.search_grep(%{
              "pattern" => "concurrent.*pattern",
              "paths" => test_files,
              "max_matches" => 50
            })
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All searches should succeed and find same results
      for {:ok, result} <- results do
        # One match per file
        assert result.total_matches == 10
        assert length(result.matches) == 10
      end
    end

    property "grep finds patterns correctly in various content" do
      check all(
              pattern <- string(:alphanumeric, min_length: 1, max_length: 20),
              content_lines <-
                list_of(string(:printable, max_length: 100), min_length: 1, max_length: 50)
            ) do
        # Create test file with known pattern
        content_with_pattern =
          [
            "Line without pattern",
            "Line with #{pattern} in it",
            "Another line"
          ] ++ content_lines

        test_file = create_grep_test_file(Enum.join(content_with_pattern, "\n"))

        assert {:ok, result} =
                 Foundation.search_grep(%{
                   "pattern" => pattern,
                   "paths" => [test_file],
                   "include_line_numbers" => true
                 })

        # Should find at least one match (the line we added)
        assert result.total_matches >= 1

        # All matches should contain the pattern
        for match <- result.matches do
          assert String.contains?(match.line, pattern)
        end

        # Cleanup
        File.rm(test_file)
      end
    end
  end

  describe "integration and edge cases" do
    test "search operations work with various file encodings" do
      # UTF-8 file
      utf8_file = Path.join(@test_root, "utf8_test.txt")
      File.write!(utf8_file, "Hello 🌍 UTF-8 čeština\nPattern here 中文\n")

      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "Pattern",
                 "paths" => [utf8_file]
               })

      assert result.total_matches == 1

      # Glob should find the file
      assert {:ok, glob_result} =
               Foundation.search_glob(%{
                 "pattern" => "utf8_*",
                 "base_path" => @test_root
               })

      assert "utf8_test.txt" in glob_result.files
    end

    test "handles files with very long lines" do
      long_line = String.duplicate("x", 100_000) <> " pattern " <> String.duplicate("y", 100_000)
      long_line_file = create_grep_test_file(long_line)

      # Should handle long lines without issues
      assert {:ok, result} =
               Foundation.search_grep(%{
                 "pattern" => "pattern",
                 "paths" => [long_line_file]
               })

      assert result.total_matches == 1
    end

    test "error handling for file permission issues" do
      if System.find_executable("chmod") do
        restricted_file = Path.join(@test_root, "restricted_search.txt")
        File.write!(restricted_file, "content with pattern")
        System.cmd("chmod", ["000", restricted_file])

        # Grep should handle permission errors gracefully
        assert {:ok, result} =
                 Foundation.search_grep(%{
                   "pattern" => "pattern",
                   "paths" => [restricted_file]
                 })

        # Should not crash, may have no matches due to permissions
        assert is_integer(result.total_matches)

        # Restore permissions for cleanup
        System.cmd("chmod", ["644", restricted_file])
      end
    end

    test "integration with PathGuard security" do
      # Verify that security validation is called
      # This is integration testing - actual security is tested in PathGuard tests

      # Glob with dangerous pattern
      assert {:error, _} =
               Foundation.search_glob(%{
                 "pattern" => "../../../*",
                 "base_path" => @test_root
               })

      # Grep with dangerous path
      assert {:error, _} =
               Foundation.search_grep(%{
                 "pattern" => "anything",
                 "paths" => ["/etc/passwd"]
               })
    end

    test "MCP protocol compliance" do
      specs = Foundation.tool_specs()

      # Verify search tool specs
      for tool_name <- ["search.glob", "search.grep"] do
        assert Map.has_key?(specs, tool_name)

        spec = specs[tool_name]

        # Required MCP fields
        assert is_binary(spec.name)
        assert is_binary(spec.description)
        assert is_function(spec.execute_fn, 1)
        assert is_map(spec.input_schema)
        assert spec.category == :search
        assert spec.read_only? == true
        assert spec.auth_scope == "mcp:read"

        # Schema validation
        assert spec.input_schema["type"] == "object"
        assert is_map(spec.input_schema["properties"])
      end
    end
  end

  # Helper functions

  defp create_test_file_structure do
    structure = %{
      lib_dir: Path.join(@test_root, "lib"),
      test_dir: Path.join(@test_root, "test"),
      config_dir: Path.join(@test_root, "config"),
      docs_dir: Path.join(@test_root, "docs")
    }

    # Create directories
    for {_key, dir} <- structure do
      File.mkdir_p!(dir)
    end

    # Create lib files
    File.write!(Path.join(structure.lib_dir, "main_module.ex"), """
    defmodule MainModule do
      @moduledoc "Main application module"

      def start do
        :ok
      end

      def stop do
        :ok
      end
    end
    """)

    File.write!(Path.join(structure.lib_dir, "helper_module.ex"), """
    defmodule HelperModule do
      @moduledoc "Helper utilities"

      def helper_function do
        "helper result"
      end
    end
    """)

    # Create nested lib structure
    nested_lib = Path.join([structure.lib_dir, "nested", "deep"])
    File.mkdir_p!(nested_lib)

    File.write!(Path.join(nested_lib, "nested_module.ex"), """
    defmodule Nested.Deep.Module do
      def nested_function do
        :nested
      end
    end
    """)

    # Create test files
    File.write!(Path.join(structure.test_dir, "test_main.exs"), """
    defmodule MainModuleTest do
      use ExUnit.Case

      test "main module works" do
        assert MainModule.start() == :ok
      end
    end
    """)

    File.write!(Path.join(structure.test_dir, "test_helper_test.exs"), """
    defmodule HelperModuleTest do
      use ExUnit.Case

      test "helper function works" do
        assert HelperModule.helper_function() == "helper result"
      end
    end
    """)

    # Create config files
    File.write!(Path.join(structure.config_dir, "config.exs"), """
    import Config

    config :my_app,
      key: "value",
      debug: true
    """)

    File.write!(Path.join(structure.config_dir, "prod.exs"), """
    import Config

    config :my_app,
      debug: false
    """)

    # Create documentation
    File.write!(Path.join(structure.docs_dir, "README.md"), """
    # Project Documentation

    This is the main documentation file.

    ## Configuration

    See config/config.exs for configuration options.

    ## Testing

    Run tests with `mix test`.
    """)

    File.write!(Path.join(structure.docs_dir, "API.md"), """
    # API Documentation

    ## MainModule

    - `start/0` - starts the application
    - `stop/0` - stops the application

    ## HelperModule

    - `helper_function/0` - returns helper result
    """)

    # Create mixed file types
    File.write!(Path.join(@test_root, "mix.exs"), """
    defmodule MyProject.MixProject do
      use Mix.Project

      def project do
        [
          app: :my_project,
          version: "0.1.0"
        ]
      end
    end
    """)

    File.write!(Path.join(@test_root, "data.json"), """
    {
      "name": "test data",
      "values": [1, 2, 3]
    }
    """)

    structure
  end

  defp create_grep_test_file(content) do
    file_path = Path.join(@test_root, "grep_test_#{:rand.uniform(1_000_000)}.txt")
    File.write!(file_path, content)
    file_path
  end
end
