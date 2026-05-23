defmodule Prismatic.MCP.FoundationFileOpsTest do
  @moduledoc """
  Comprehensive test suite for Foundation 13-15 file operations tools.

  Tests file.read, file.write, and file.edit with focus on:
  - All success and failure scenarios
  - Path validation and security boundaries
  - Content validation and authorization
  - Performance characteristics
  - Integration with existing infrastructure
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureLog

  alias Prismatic.MCP.Foundation
  alias Prismatic.MCP.PathGuard
  alias Prismatic.MCP.ContentGuard

  @moduletag :foundation_file_ops

  # Test configuration
  @test_root "tmp/foundation_file_ops_test"
  # 1MB
  @large_file_size 1024 * 1024
  # 10MB
  @very_large_file_size 10 * 1024 * 1024
  @max_test_files 100

  setup_all do
    # Global test setup
    Application.put_env(:prismatic_mcp, :test_mode, true)
    Application.put_env(:prismatic_mcp, :file_size_limit, @very_large_file_size + 1024)

    on_exit(fn ->
      Application.delete_env(:prismatic_mcp, :test_mode)
      Application.delete_env(:prismatic_mcp, :file_size_limit)
    end)

    :ok
  end

  setup do
    # Clean test directory
    if File.exists?(@test_root), do: File.rm_rf!(@test_root)
    File.mkdir_p!(@test_root)

    # Create test files
    test_files = create_test_files()

    on_exit(fn ->
      if File.exists?(@test_root), do: File.rm_rf!(@test_root)
    end)

    %{test_files: test_files}
  end

  describe "file.read (Foundation 13)" do
    test "reads small text file successfully", %{test_files: files} do
      file_path = files.small_text

      assert {:ok, result} = Foundation.file_read(%{"path" => file_path})

      # Verify response structure
      assert %{
               path: ^file_path,
               content: content,
               lines_read: lines_read,
               encoding: :utf8,
               timestamp: timestamp
             } = result

      # Verify content
      assert is_binary(content)
      assert String.contains?(content, "Test content")
      assert is_integer(lines_read)
      assert lines_read > 0

      # Verify timestamp format
      assert {:ok, _} = DateTime.from_iso8601(timestamp)
    end

    test "handles large file with pagination" do
      large_file = create_large_file(@large_file_size)

      # Test with limit
      assert {:ok, result1} =
               Foundation.file_read(%{
                 "path" => large_file,
                 "limit" => 100
               })

      lines1 = String.split(result1.content, "\n")
      # 100 + potential empty line
      assert length(lines1) <= 101

      # Test with offset
      assert {:ok, result2} =
               Foundation.file_read(%{
                 "path" => large_file,
                 "offset" => 50,
                 "limit" => 100
               })

      lines2 = String.split(result2.content, "\n")
      assert length(lines2) <= 101

      # Content should be different due to offset
      assert result1.content != result2.content
    end

    test "handles binary file gracefully" do
      binary_file = create_binary_file()

      assert {:ok, result} = Foundation.file_read(%{"path" => binary_file})

      # Should handle binary content without crashing
      assert is_binary(result.content)
      assert result.encoding == :utf8
    end

    test "validates file path security" do
      dangerous_paths = [
        "/etc/passwd",
        "../../../etc/passwd",
        "~/.ssh/id_rsa",
        "/dev/null",
        "/proc/version",
        "../../../../etc/shadow"
      ]

      for path <- dangerous_paths do
        assert {:error, message} = Foundation.file_read(%{"path" => path})
        assert message =~ "Path validation failed"
      end
    end

    test "handles non-existent file" do
      assert {:error, message} = Foundation.file_read(%{"path" => "non_existent_file.txt"})
      assert message =~ "File read failed"
    end

    test "handles permission denied" do
      if System.find_executable("chmod") do
        restricted_file = Path.join(@test_root, "restricted.txt")
        File.write!(restricted_file, "restricted content")
        System.cmd("chmod", ["000", restricted_file])

        assert {:error, message} = Foundation.file_read(%{"path" => restricted_file})
        assert message =~ "File read failed"

        # Restore permissions for cleanup
        System.cmd("chmod", ["644", restricted_file])
      end
    end

    test "performance with very large file" do
      very_large_file = create_large_file(@very_large_file_size)

      {duration_microseconds, {:ok, result}} =
        :timer.tc(fn ->
          Foundation.file_read(%{
            "path" => very_large_file,
            "limit" => 1000
          })
        end)

      # Should complete within reasonable time (< 5 seconds)
      assert duration_microseconds < 5_000_000

      # Should have reasonable amount of content
      assert byte_size(result.content) > 0
      assert result.lines_read <= 1000
    end

    property "handles various limit and offset combinations" do
      file_path = create_test_file_with_lines(100)

      check all(
              limit <- positive_integer() |> filter(&(&1 <= 200)),
              offset <- non_negative_integer() |> filter(&(&1 <= 150))
            ) do
        assert {:ok, result} =
                 Foundation.file_read(%{
                   "path" => file_path,
                   "limit" => limit,
                   "offset" => offset
                 })

        # Should not exceed limit
        lines = String.split(result.content, "\n", trim: false)
        # +1 for potential empty line
        assert length(lines) <= limit + 1

        # Should respect offset
        if offset > 0 and result.content != "" do
          refute String.starts_with?(String.trim(result.content), "Line 1")
        end
      end
    end
  end

  describe "file.write (Foundation 14)" do
    test "writes new file successfully" do
      new_file = Path.join(@test_root, "new_file.ex")
      content = "defmodule NewTest do\n  def hello, do: :world\nend\n"

      assert {:ok, result} =
               Foundation.file_write(%{
                 "path" => new_file,
                 "content" => content
               })

      # Verify response structure
      assert %{
               path: ^new_file,
               bytes_written: bytes_written,
               backup_path: backup_path,
               encoding: :utf8,
               timestamp: timestamp
             } = result

      # Verify write details
      assert bytes_written == byte_size(content)
      # No backup for new file
      assert backup_path == nil
      assert {:ok, _} = DateTime.from_iso8601(timestamp)

      # Verify file was actually written
      assert File.exists?(new_file)
      assert File.read!(new_file) == content
    end

    test "creates backup when overwriting existing file", %{test_files: files} do
      original_content = File.read!(files.small_text)
      new_content = "# This is new content\ndefmodule Updated, do: :ok\n"

      assert {:ok, result} =
               Foundation.file_write(%{
                 "path" => files.small_text,
                 "content" => new_content,
                 "backup" => true
               })

      # Verify backup was created
      assert result.backup_path != nil
      assert File.exists?(result.backup_path)
      assert File.read!(result.backup_path) == original_content

      # Verify new content was written
      assert File.read!(files.small_text) == new_content

      # Backup should have timestamp in name
      assert String.contains?(result.backup_path, ".backup.")
    end

    test "skips backup when disabled", %{test_files: files} do
      new_content = "No backup version\n"

      assert {:ok, result} =
               Foundation.file_write(%{
                 "path" => files.small_text,
                 "content" => new_content,
                 "backup" => false
               })

      assert result.backup_path == nil
      assert File.read!(files.small_text) == new_content
    end

    test "creates parent directories when enabled" do
      nested_file = Path.join([@test_root, "deep", "nested", "dirs", "file.ex"])
      content = "# Deep nested file\ndefmodule DeepTest, do: :ok\n"

      assert {:ok, result} =
               Foundation.file_write(%{
                 "path" => nested_file,
                 "content" => content,
                 "create_dirs" => true
               })

      assert File.exists?(nested_file)
      assert File.read!(nested_file) == content

      # Verify parent directories were created
      assert File.dir?(Path.dirname(nested_file))
    end

    test "fails when parent directory doesn't exist and create_dirs is false" do
      nested_file = Path.join([@test_root, "missing_dir", "file.ex"])
      content = "test content"

      assert {:error, message} =
               Foundation.file_write(%{
                 "path" => nested_file,
                 "content" => content,
                 "create_dirs" => false
               })

      assert message =~ "File write failed"
    end

    test "validates path security" do
      dangerous_paths = [
        "/etc/passwd",
        "/tmp/../etc/passwd",
        "~/.bashrc",
        "/dev/null",
        "../../../sensitive.txt"
      ]

      for path <- dangerous_paths do
        assert {:error, message} =
                 Foundation.file_write(%{
                   "path" => path,
                   "content" => "malicious content"
                 })

        assert message =~ "Path validation failed"
      end
    end

    test "validates content security" do
      safe_file = Path.join(@test_root, "test_content_security.txt")

      sensitive_contents = [
        "password = \"secret123\"",
        "API_KEY = '***REMOVED***'",
        "aws_secret_access_key: super_secret",
        "-----BEGIN PRIVATE KEY-----",
        "token: ghp_xxxxxxxxxxxxxxxxxxxx"
      ]

      for content <- sensitive_contents do
        assert {:error, message} =
                 Foundation.file_write(%{
                   "path" => safe_file,
                   "content" => content
                 })

        assert message =~ "Content validation failed" or message =~ "Sensitive content"
      end
    end

    test "handles large file write performance" do
      large_content = String.duplicate("Line #{:rand.uniform(1000)}\n", 100_000)
      large_file = Path.join(@test_root, "large_write_test.txt")

      {duration_microseconds, {:ok, result}} =
        :timer.tc(fn ->
          Foundation.file_write(%{
            "path" => large_file,
            "content" => large_content
          })
        end)

      # Should complete within reasonable time (< 10 seconds)
      assert duration_microseconds < 10_000_000

      # Verify write was successful
      assert result.bytes_written == byte_size(large_content)
      assert File.read!(large_file) == large_content
    end

    test "handles concurrent writes safely" do
      base_file = Path.join(@test_root, "concurrent_test")

      # Launch concurrent writes
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            file_path = "#{base_file}_#{i}.txt"
            content = "Content from task #{i}\n"

            Foundation.file_write(%{
              "path" => file_path,
              "content" => content
            })
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All writes should succeed
      for {:ok, result} <- results do
        assert result.bytes_written > 0
        assert File.exists?(result.path)
      end
    end

    property "writes various content types correctly" do
      check all(
              content <-
                string(:printable) |> filter(&(byte_size(&1) > 0 and byte_size(&1) < 10_000))
            ) do
        file_path = Path.join(@test_root, "prop_test_#{:rand.uniform(1_000_000)}.txt")

        assert {:ok, result} =
                 Foundation.file_write(%{
                   "path" => file_path,
                   "content" => content
                 })

        assert result.bytes_written == byte_size(content)
        assert File.read!(file_path) == content

        # Cleanup
        File.rm(file_path)
      end
    end
  end

  describe "file.edit (Foundation 15)" do
    test "performs exact string replacement", %{test_files: files} do
      original_content = File.read!(files.elixir_module)
      old_string = "def hello"
      new_string = "def greetings"

      assert {:ok, result} =
               Foundation.file_edit(%{
                 "path" => files.elixir_module,
                 "old_string" => old_string,
                 "new_string" => new_string
               })

      # Verify response structure
      assert %{
               path: _path,
               replacements_made: 1,
               bytes_written: bytes_written,
               backup_path: backup_path,
               timestamp: timestamp
             } = result

      # Verify replacement
      new_content = File.read!(files.elixir_module)
      assert new_content =~ "def greetings"
      refute new_content =~ "def hello"
      assert bytes_written == byte_size(new_content)

      # Verify backup
      assert backup_path != nil
      assert File.read!(backup_path) == original_content

      # Verify timestamp
      assert {:ok, _} = DateTime.from_iso8601(timestamp)
    end

    test "handles multiple replacements with replace_all" do
      content_with_duplicates = """
      def test_function do
        :test
      end

      def test_function do
        :another_test
      end
      """

      dup_file = Path.join(@test_root, "duplicates.ex")
      File.write!(dup_file, content_with_duplicates)

      assert {:ok, result} =
               Foundation.file_edit(%{
                 "path" => dup_file,
                 "old_string" => "test_function",
                 "new_string" => "sample_function",
                 "replace_all" => true
               })

      assert result.replacements_made == 2

      new_content = File.read!(dup_file)
      # 2 replacements = 3 parts
      assert String.split(new_content, "sample_function") |> length() == 3
      refute new_content =~ "test_function"
    end

    test "fails on multiple matches when replace_all is false" do
      content_with_duplicates = """
      hello world
      hello universe
      """

      dup_file = Path.join(@test_root, "multiple_matches.txt")
      File.write!(dup_file, content_with_duplicates)

      assert {:error, message} =
               Foundation.file_edit(%{
                 "path" => dup_file,
                 "old_string" => "hello",
                 "new_string" => "hi",
                 "replace_all" => false
               })

      assert message =~ "Multiple matches found"
    end

    test "fails when old_string not found" do
      assert {:error, message} =
               Foundation.file_edit(%{
                 "path" => create_simple_test_file(),
                 "old_string" => "nonexistent_string_xyz",
                 "new_string" => "replacement"
               })

      assert message =~ "String not found"
    end

    test "fails when old_string equals new_string" do
      assert {:error, message} =
               Foundation.file_edit(%{
                 "path" => create_simple_test_file(),
                 "old_string" => "hello",
                 "new_string" => "hello"
               })

      assert message =~ "must be different"
    end

    test "handles multiline string replacements" do
      multiline_file = create_multiline_test_file()

      old_string = """
      def complex_function(arg1, arg2) do
        result = arg1 + arg2
        {:ok, result}
      end
      """

      new_string = """
      def complex_function(arg1, arg2) do
        result = arg1 * arg2
        {:ok, result}
      end
      """

      assert {:ok, result} =
               Foundation.file_edit(%{
                 "path" => multiline_file,
                 "old_string" => old_string,
                 "new_string" => new_string
               })

      assert result.replacements_made == 1

      new_content = File.read!(multiline_file)
      assert new_content =~ "arg1 * arg2"
      refute new_content =~ "arg1 + arg2"
    end

    test "skips backup when disabled" do
      test_file = create_simple_test_file()

      assert {:ok, result} =
               Foundation.file_edit(%{
                 "path" => test_file,
                 "old_string" => "test",
                 "new_string" => "edited",
                 "backup" => false
               })

      assert result.backup_path == nil
    end

    test "validates path security" do
      dangerous_paths = [
        "/etc/hosts",
        "../../../etc/passwd",
        "~/.bash_profile"
      ]

      for path <- dangerous_paths do
        assert {:error, message} =
                 Foundation.file_edit(%{
                   "path" => path,
                   "old_string" => "anything",
                   "new_string" => "malicious"
                 })

        assert message =~ "Path validation failed"
      end
    end

    test "handles large file edit performance" do
      large_file = create_large_file(@large_file_size)

      {duration_microseconds, {:ok, result}} =
        :timer.tc(fn ->
          Foundation.file_edit(%{
            "path" => large_file,
            "old_string" => "Line 1000:",
            "new_string" => "Modified Line 1000:",
            "replace_all" => false
          })
        end)

      # Should complete within reasonable time (< 10 seconds)
      assert duration_microseconds < 10_000_000

      # Verify edit was successful
      assert result.replacements_made == 1
    end

    property "preserves file integrity during edits" do
      check all(
              old_str <-
                string(:printable, min_length: 1, max_length: 50)
                |> filter(&(!String.contains?(&1, ["\n", "\r"]))),
              new_str <-
                string(:printable, min_length: 1, max_length: 50)
                |> filter(&(!String.contains?(&1, ["\n", "\r"]) and &1 != old_str))
            ) do
        # Create file with known content
        test_file = Path.join(@test_root, "prop_edit_#{:rand.uniform(1_000_000)}.txt")
        original_content = "Before #{old_str} After"
        File.write!(test_file, original_content)

        assert {:ok, result} =
                 Foundation.file_edit(%{
                   "path" => test_file,
                   "old_string" => old_str,
                   "new_string" => new_str
                 })

        # Verify replacement
        new_content = File.read!(test_file)
        assert new_content == "Before #{new_str} After"
        assert result.replacements_made == 1

        # Cleanup
        File.rm(test_file)
        if result.backup_path, do: File.rm(result.backup_path)
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles empty file operations" do
      empty_file = Path.join(@test_root, "empty.txt")
      File.write!(empty_file, "")

      # Read empty file
      assert {:ok, result} = Foundation.file_read(%{"path" => empty_file})
      assert result.content == ""
      assert result.lines_read == 0

      # Write to empty file
      assert {:ok, _result} =
               Foundation.file_write(%{
                 "path" => empty_file,
                 "content" => "now has content"
               })

      # Edit empty file (should fail)
      empty_file2 = Path.join(@test_root, "empty2.txt")
      File.write!(empty_file2, "")

      assert {:error, _message} =
               Foundation.file_edit(%{
                 "path" => empty_file2,
                 "old_string" => "anything",
                 "new_string" => "replacement"
               })
    end

    test "handles files with unusual characters" do
      unicode_file = Path.join(@test_root, "unicode_test.txt")
      unicode_content = "Hello 🌍 Český text áčšřžýíé 中文 🚀\n"

      # Write unicode content
      assert {:ok, _result} =
               Foundation.file_write(%{
                 "path" => unicode_file,
                 "content" => unicode_content
               })

      # Read unicode content
      assert {:ok, result} = Foundation.file_read(%{"path" => unicode_file})
      assert result.content == unicode_content

      # Edit unicode content
      assert {:ok, _result} =
               Foundation.file_edit(%{
                 "path" => unicode_file,
                 "old_string" => "🌍",
                 "new_string" => "🌎"
               })

      new_content = File.read!(unicode_file)
      assert new_content =~ "🌎"
      refute new_content =~ "🌍"
    end

    test "handles files with very long lines" do
      long_line = String.duplicate("x", 100_000)
      long_line_file = Path.join(@test_root, "long_lines.txt")
      File.write!(long_line_file, "#{long_line}\nshort line\n#{long_line}")

      # Should handle reading
      assert {:ok, result} = Foundation.file_read(%{"path" => long_line_file})
      assert String.contains?(result.content, "short line")

      # Should handle editing
      assert {:ok, _result} =
               Foundation.file_edit(%{
                 "path" => long_line_file,
                 "old_string" => "short line",
                 "new_string" => "modified line"
               })
    end
  end

  describe "integration with MCP protocol" do
    test "tool specs are properly formatted" do
      specs = Foundation.tool_specs()

      file_tools = ["file.read", "file.write", "file.edit"]

      for tool_name <- file_tools do
        assert Map.has_key?(specs, tool_name)

        spec = specs[tool_name]

        # Verify required fields
        assert is_binary(spec.name)
        assert is_binary(spec.description)
        assert is_function(spec.execute_fn, 1)
        assert is_map(spec.input_schema)
        assert spec.input_schema["type"] == "object"

        # Verify category
        assert spec.category == :file

        # Verify auth requirements
        assert is_binary(spec.auth_scope)
        assert spec.auth_scope in ["mcp:read", "mcp:exec"]
      end
    end

    test "JSON schema validation works correctly" do
      # This would integrate with ex_json_schema if available
      # For now, we verify the schema structure manually

      file_read_spec = Foundation.tool_specs()["file.read"]
      schema = file_read_spec.input_schema

      # Required properties
      assert schema["properties"]["path"]["type"] == "string"
      assert "path" in schema["required"]

      # Optional properties should have defaults or be optional
      limit_prop = get_in(schema, ["properties", "limit"])

      if limit_prop do
        assert limit_prop["type"] == "integer" or limit_prop["type"] == "number"
      end
    end
  end

  # Helper functions

  defp create_test_files do
    files = %{
      small_text: Path.join(@test_root, "small_test.txt"),
      elixir_module: Path.join(@test_root, "test_module.ex"),
      json_data: Path.join(@test_root, "test_data.json"),
      markdown: Path.join(@test_root, "README.md")
    }

    # Small text file
    File.write!(files.small_text, """
    Test content for file operations
    Line 2 with some data
    Line 3 with more content
    """)

    # Elixir module file
    File.write!(files.elixir_module, """
    defmodule TestModule do
      @moduledoc "Test module for file operations"

      def hello do
        "world"
      end

      def goodbye do
        "farewell"
      end
    end
    """)

    # JSON data file
    File.write!(files.json_data, """
    {
      "name": "Test Data",
      "version": "1.0.0",
      "items": [
        {"id": 1, "value": "first"},
        {"id": 2, "value": "second"}
      ]
    }
    """)

    # Markdown file
    File.write!(files.markdown, """
    # Test Documentation

    This is a test markdown file.

    ## Features

    - Feature 1
    - Feature 2

    ## Code Example

    ```elixir
    def example, do: :ok
    ```
    """)

    files
  end

  defp create_large_file(size_bytes) do
    file_path = Path.join(@test_root, "large_test_#{size_bytes}.txt")

    # Calculate number of lines needed
    line_template = "Line ~6..0B: This is test content with some data ~10..0B\n"
    line_size = String.length(:io_lib.format(line_template, [999_999, 9_999_999_999]))
    num_lines = div(size_bytes, line_size) + 1

    content =
      for i <- 1..num_lines do
        :io_lib.format("Line ~6..0B: This is test content with some data ~10..0B\n", [
          i,
          :rand.uniform(9_999_999_999)
        ])
      end

    File.write!(file_path, content)
    file_path
  end

  defp create_binary_file do
    file_path = Path.join(@test_root, "binary_test.bin")

    # Create some binary content
    binary_content = for _i <- 1..1000, into: <<>>, do: <<:rand.uniform(256) - 1>>

    File.write!(file_path, binary_content)
    file_path
  end

  defp create_simple_test_file do
    file_path = Path.join(@test_root, "simple_#{:rand.uniform(1_000_000)}.txt")
    File.write!(file_path, "This is a simple test file for editing.")
    file_path
  end

  defp create_multiline_test_file do
    file_path = Path.join(@test_root, "multiline_#{:rand.uniform(1_000_000)}.ex")

    content = """
    defmodule MultilineTest do
      @moduledoc "Test module for multiline edits"

      def simple_function do
        :simple
      end

      def complex_function(arg1, arg2) do
        result = arg1 + arg2
        {:ok, result}
      end

      def another_function do
        :another
      end
    end
    """

    File.write!(file_path, content)
    file_path
  end

  defp create_test_file_with_lines(num_lines) do
    file_path = Path.join(@test_root, "lines_#{num_lines}.txt")

    content =
      for i <- 1..num_lines do
        "Line #{i}: Content for line number #{i}\n"
      end

    File.write!(file_path, content)
    file_path
  end
end
