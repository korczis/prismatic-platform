defmodule PrismaticWeb.Docs.ScannerTest do
  use ExUnit.Case, async: false

  import Mox

  alias PrismaticWeb.Docs.Scanner

  describe "scan_documentation/1" do
    test "skips missing files without excessive logs" do
      # Simulate missing files by passing non-existent paths
      missing_files = ["nonexistent1.md", "nonexistent2.md"]

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          result = Scanner.scan_documentation(files: missing_files)
          assert is_list(result)
          assert Enum.empty?(result)
        end)

      # Should not log each missing file individually
      refute log =~ "nonexistent1.md"
      refute log =~ "nonexistent2.md"
      # Should log a summary
      assert log =~ "Missing files"
    end

    test "logs a summary of missing files" do
      missing_files = ["missing_a.md", "missing_b.md"]

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          _ = Scanner.scan_documentation(files: missing_files)
        end)

      assert log =~ "Missing files"
      assert log =~ "missing_a.md"
      assert log =~ "missing_b.md"
    end

    test "validates scan list accuracy" do
      # Simulate a mix of present and missing files
      files = ["present.md", "missing.md"]
      # We'll stub Scanner.scan_file/1 to simulate file presence
      expect(Scanner, :scan_file, fn
        "present.md" -> {:ok, %{file: "present.md"}}
        "missing.md" -> {:error, :enoent}
      end)

      result = Scanner.scan_documentation(files: files)
      assert Enum.any?(result, &(&1[:file] == "present.md"))
      refute Enum.any?(result, &(&1[:file] == "missing.md"))
    end
  end
end
