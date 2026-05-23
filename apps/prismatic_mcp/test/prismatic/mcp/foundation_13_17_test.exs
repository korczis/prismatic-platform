defmodule Prismatic.MCP.Foundation1317Test do
  @moduledoc """
  Tests for Foundation 13-17 file and search tools.

  Tests the five new Claude Code compatibility tools:
  - file.read (Foundation 13)
  - file.write (Foundation 14)
  - file.edit (Foundation 15)
  - search.glob (Foundation 16)
  - search.grep (Foundation 17)
  """

  use ExUnit.Case

  import ExUnit.CaptureLog

  alias Prismatic.MCP.Foundation
  alias Prismatic.MCP.PathGuard
  alias Prismatic.MCP.ContentGuard

  @moduletag :foundation_tools

  # Test file setup
  @test_dir "tmp/foundation_test"
  @test_file Path.join(@test_dir, "test.ex")
  @test_content """
  defmodule Test do
    @moduledoc "Test module for Foundation tools"

    def hello do
      "world"
    end
  end
  """

  setup do
    # Clean up and setup test directory
    if File.exists?(@test_dir), do: File.rm_rf!(@test_dir)
    File.mkdir_p!(@test_dir)
    File.write!(@test_file, @test_content)

    on_exit(fn ->
      if File.exists?(@test_dir), do: File.rm_rf!(@test_dir)
    end)

    :ok
  end

  describe "Foundation.tool_specs/0" do
    test "includes all 17 Foundation tools" do
      specs = Foundation.tool_specs()

      assert map_size(specs) == 17

      # Check Foundation 13-17 tools are included
      assert Map.has_key?(specs, "file.read")
      assert Map.has_key?(specs, "file.write")
      assert Map.has_key?(specs, "file.edit")
      assert Map.has_key?(specs, "search.glob")
      assert Map.has_key?(specs, "search.grep")
    end

    test "file tools have correct configuration" do
      specs = Foundation.tool_specs()

      # file.read should be read-only
      read_spec = specs["file.read"]
      assert read_spec.read_only? == true
      assert read_spec.auth_scope == "mcp:read"
      assert read_spec.category == :file

      # file.write should be mutating
      write_spec = specs["file.write"]
      assert write_spec.read_only? == false
      assert write_spec.auth_scope == "mcp:exec"
      assert write_spec.category == :file
      assert write_spec.audit_class == :persist
    end
  end

  describe "file.read (Foundation 13)" do
    test "reads existing file successfully" do
      params = %{"path" => @test_file}

      assert {:ok, result} = Foundation.file_read(params)
      assert result[:content] == @test_content
      assert result[:path] == Path.expand(@test_file)
      assert result[:encoding] == :utf8
      assert is_integer(result[:lines_read])
    end

    test "handles non-existent file" do
      params = %{"path" => "non_existent_file.txt"}

      assert {:error, message} = Foundation.file_read(params)
      assert message =~ "File read failed"
    end

    test "respects limit parameter" do
      params = %{"path" => @test_file, "limit" => 2}

      assert {:ok, result} = Foundation.file_read(params)
      lines = String.split(result[:content], "\n")
      # limit + potential empty line at end
      assert length(lines) <= 3
    end

    test "respects offset parameter" do
      params = %{"path" => @test_file, "offset" => 1}

      assert {:ok, result} = Foundation.file_read(params)
      refute String.starts_with?(result[:content], "defmodule")
    end

    test "validates path security" do
      params = %{"path" => "../../../etc/passwd"}

      assert {:error, message} = Foundation.file_read(params)
      assert message =~ "File read failed"
    end
  end

  describe "file.write (Foundation 14)" do
    test "writes new file successfully" do
      new_file = Path.join(@test_dir, "new_file.ex")
      content = "# New test file\ndefmodule NewTest, do: :ok\n"
      params = %{"path" => new_file, "content" => content}

      assert {:ok, result} = Foundation.file_write(params)
      assert result[:bytes_written] == byte_size(content)
      assert result[:path] == Path.expand(new_file)
      assert result[:encoding] == :utf8

      # Verify file was actually written
      assert File.read!(new_file) == content
    end

    test "creates backup when overwriting existing file" do
      new_content = "# Modified content\ndefmodule Modified, do: :ok\n"
      params = %{"path" => @test_file, "content" => new_content, "backup" => true}

      assert {:ok, result} = Foundation.file_write(params)
      assert result[:backup_path] != nil
      assert File.exists?(result[:backup_path])

      # Original content should be in backup
      assert File.read!(result[:backup_path]) == @test_content
      # New content should be in original file
      assert File.read!(@test_file) == new_content
    end

    test "skips backup when disabled" do
      new_content = "# No backup content\n"
      params = %{"path" => @test_file, "content" => new_content, "backup" => false}

      assert {:ok, result} = Foundation.file_write(params)
      assert result[:backup_path] == nil
    end

    test "creates parent directories when enabled" do
      nested_file = Path.join([@test_dir, "nested", "deep", "file.ex"])
      content = "# Deep nested file\n"
      params = %{"path" => nested_file, "content" => content, "create_dirs" => true}

      assert {:ok, result} = Foundation.file_write(params)
      assert File.exists?(nested_file)
      assert File.read!(nested_file) == content
    end

    test "validates path security" do
      params = %{"path" => "/etc/passwd", "content" => "hacker content"}

      assert {:error, message} = Foundation.file_write(params)
      assert message =~ "File write failed"
    end
  end

  describe "file.edit (Foundation 15)" do
    test "performs exact string replacement" do
      old_string = ~s[def hello do\n    "world"\n  end]
      new_string = ~s[def hello do\n    "universe"\n  end]
      params = %{"path" => @test_file, "old_string" => old_string, "new_string" => new_string}

      assert {:ok, result} = Foundation.file_edit(params)
      assert result[:replacements_made] == 1
      assert result[:backup_path] != nil

      # Verify replacement happened
      content = File.read!(@test_file)
      assert content =~ "universe"
      refute content =~ ~s["world"]
    end

    test "fails when old_string not found" do
      params = %{
        "path" => @test_file,
        "old_string" => "non_existent_string",
        "new_string" => "replacement"
      }

      assert {:error, message} = Foundation.file_edit(params)
      assert message =~ "String not found"
    end

    test "fails when old_string and new_string are identical" do
      params = %{
        "path" => @test_file,
        "old_string" => "hello",
        "new_string" => "hello"
      }

      assert {:error, message} = Foundation.file_edit(params)
      assert message =~ "must be different"
    end

    test "handles replace_all option" do
      # Create file with multiple occurrences
      content_with_duplicates = """
      def hello, do: :world
      def hello, do: :world
      """

      dup_file = Path.join(@test_dir, "duplicates.ex")
      File.write!(dup_file, content_with_duplicates)

      params = %{
        "path" => dup_file,
        "old_string" => ":world",
        "new_string" => ":universe",
        "replace_all" => true
      }

      assert {:ok, result} = Foundation.file_edit(params)
      assert result[:replacements_made] == 2

      content = File.read!(dup_file)
      refute content =~ ":world"
      assert content =~ ":universe"
    end
  end

  describe "search.glob (Foundation 16)" do
    setup do
      # Create additional test files with different extensions
      File.write!(Path.join(@test_dir, "test1.exs"), "# Test script 1")
      File.write!(Path.join(@test_dir, "test2.md"), "# Markdown file")
      File.mkdir_p!(Path.join(@test_dir, "subdir"))
      File.write!(Path.join([@test_dir, "subdir", "nested.ex"]), "# Nested file")
      :ok
    end

    test "finds files with simple glob pattern" do
      params = %{"pattern" => "*.ex", "base_path" => @test_dir}

      assert {:ok, result} = Foundation.search_glob(params)
      assert length(result[:files]) >= 1
      assert "test.ex" in result[:files]
      assert result[:pattern] == "*.ex"
      assert result[:total_found] == length(result[:files])
    end

    test "finds files with recursive glob pattern" do
      params = %{"pattern" => "**/*.ex", "base_path" => @test_dir}

      assert {:ok, result} = Foundation.search_glob(params)
      files = result[:files]
      assert "test.ex" in files
      assert Enum.any?(files, &String.contains?(&1, "subdir/nested.ex"))
    end

    test "respects limit parameter" do
      params = %{"pattern" => "*", "base_path" => @test_dir, "limit" => 2}

      assert {:ok, result} = Foundation.search_glob(params)
      assert length(result[:files]) <= 2
      assert result[:limit] == 2
    end

    test "validates glob pattern security" do
      params = %{"pattern" => "../../../*"}

      assert {:error, message} = Foundation.search_glob(params)
      assert message =~ "directory traversal"
    end
  end

  describe "search.grep (Foundation 17)" do
    setup do
      # Create files with different content for grep testing
      File.write!(Path.join(@test_dir, "grep1.ex"), """
      defmodule GrepTest1 do
        def function_to_find do
          :result
        end
      end
      """)

      File.write!(Path.join(@test_dir, "grep2.ex"), """
      defmodule GrepTest2 do
        def another_function do
          # This also has function_to_find in comment
          :other
        end
      end
      """)

      :ok
    end

    test "finds simple text pattern" do
      params = %{
        "pattern" => "function_to_find",
        "paths" => [@test_dir],
        "file_pattern" => "*.ex"
      }

      assert {:ok, result} = Foundation.search_grep(params)
      assert result[:total_matches] >= 1

      # Should find matches in both files
      matches = result[:matches]
      files_with_matches = Enum.map(matches, & &1[:file]) |> Enum.uniq()
      assert length(files_with_matches) >= 1
    end

    test "respects case sensitivity" do
      params = %{
        "pattern" => "FUNCTION_TO_FIND",
        "paths" => [@test_dir],
        "case_sensitive" => true,
        "file_pattern" => "*.ex"
      }

      assert {:ok, result} = Foundation.search_grep(params)
      assert result[:total_matches] == 0

      # Test case insensitive
      params_insensitive = Map.put(params, "case_sensitive", false)
      assert {:ok, result_insensitive} = Foundation.search_grep(params_insensitive)
      assert result_insensitive[:total_matches] > 0
    end

    test "supports regex patterns" do
      params = %{
        "pattern" => "def \\w+_function",
        "paths" => [@test_dir],
        "file_pattern" => "*.ex"
      }

      assert {:ok, result} = Foundation.search_grep(params)
      assert result[:total_matches] >= 1
    end

    test "includes line numbers when requested" do
      params = %{
        "pattern" => "defmodule",
        "paths" => [@test_dir],
        "file_pattern" => "*.ex",
        "include_line_numbers" => true
      }

      assert {:ok, result} = Foundation.search_grep(params)
      matches = result[:matches]
      assert length(matches) > 0

      first_match = List.first(matches)
      assert Map.has_key?(first_match, :line_number)
      assert is_integer(first_match[:line_number])
    end

    test "provides context lines when requested" do
      params = %{
        "pattern" => "function_to_find",
        "paths" => [@test_dir],
        "file_pattern" => "*.ex",
        "context_lines" => 1
      }

      assert {:ok, result} = Foundation.search_grep(params)
      matches = result[:matches]

      if length(matches) > 0 do
        first_match = List.first(matches)
        assert Map.has_key?(first_match, :context)
        context = first_match[:context]
        assert Map.has_key?(context, :before)
        assert Map.has_key?(context, :after)
      end
    end

    test "respects max_matches limit" do
      params = %{
        # Common pattern, should find many
        "pattern" => "def",
        "paths" => [@test_dir],
        "file_pattern" => "*.ex",
        "max_matches" => 2
      }

      assert {:ok, result} = Foundation.search_grep(params)
      assert length(result[:matches]) <= 2
      assert result[:max_matches] == 2
    end

    test "validates regex pattern" do
      params = %{
        # Unclosed bracket
        "pattern" => "[invalid_regex",
        "paths" => [@test_dir]
      }

      assert {:error, message} = Foundation.search_grep(params)
      assert message =~ "Invalid regex"
    end
  end

  describe "PathGuard integration" do
    test "file operations use PathGuard for security" do
      # This test verifies that PathGuard is being called
      # The actual security is tested in PathGuard tests

      # Attempt to read outside project boundary
      params = %{"path" => "/etc/passwd"}
      assert {:error, _} = Foundation.file_read(params)

      # Attempt to write to dangerous location
      params = %{"path" => "/tmp/dangerous.sh", "content" => "#!/bin/bash\nrm -rf /"}
      assert {:error, _} = Foundation.file_write(params)
    end
  end

  describe "ContentGuard integration" do
    test "file write operations use ContentGuard for security" do
      # Test that ContentGuard is being called
      # The actual content validation is tested in ContentGuard tests

      # Attempt to write potentially dangerous content
      dangerous_content = """
      password = "super_secret_123"
      api_key = "***REMOVED***"
      """

      params = %{
        "path" => Path.join(@test_dir, "dangerous.config"),
        "content" => dangerous_content
      }

      # Should be caught by ContentGuard sensitive patterns
      assert {:error, message} = Foundation.file_write(params)
      assert message =~ "Content validation" or message =~ "Sensitive content"
    end
  end
end
