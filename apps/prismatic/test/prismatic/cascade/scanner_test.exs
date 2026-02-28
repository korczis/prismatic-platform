defmodule Prismatic.CASCADE.ScannerTest do
  use ExUnit.Case, async: true

  alias Prismatic.CASCADE.Scanner

  @test_fixtures_dir "test/fixtures/cascade"

  setup_all do
    # Create test fixtures directory
    fixtures_path = Path.join(File.cwd!(), @test_fixtures_dir)
    File.mkdir_p!(fixtures_path)

    # Create test file with known violations
    test_file = Path.join(fixtures_path, "test_violations.ex")

    File.write!(test_file, """
    defmodule TestViolations do
      def check_empty(list) do
        if length(list) > 0 do
          :not_empty
        else
          :empty
        end
      end

      def unsafe_atom(input) do
        String.to_atom(input)
      end

      def check_records(records) do
        if records != [] do
          :has_records
        else
          :no_records
        end
      end

      def map_access(data) do
        data[:name]
      end
    end
    """)

    on_exit(fn ->
      File.rm_rf!(fixtures_path)
    end)

    {:ok, fixtures_path: fixtures_path, test_file: test_file}
  end

  describe "scan_file/2" do
    test "detects length > 0 pattern", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      length_violations =
        Enum.filter(results, fn r ->
          r.pattern.id == "D8-LENGTH-CHECK"
        end)

      assert length(length_violations) >= 1
    end

    test "detects String.to_atom pattern", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      atom_violations =
        Enum.filter(results, fn r ->
          r.pattern.id == "D7-STRING-TO-ATOM"
        end)

      assert length(atom_violations) >= 1
    end

    test "detects unsafe map access pattern", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      map_violations =
        Enum.filter(results, fn r ->
          r.pattern.id == "D13-UNSAFE-BRACKET"
        end)

      assert length(map_violations) >= 1
    end

    test "returns empty list for file with no violations", %{fixtures_path: fixtures_path} do
      clean_file = Path.join(fixtures_path, "clean_module.ex")

      File.write!(clean_file, """
      defmodule CleanModule do
        @spec greet(String.t()) :: String.t()
        def greet(name), do: "Hello, \#{name}"
      end
      """)

      {:ok, results} = Scanner.scan_file(clean_file)

      # Filter out low-confidence patterns
      high_conf_results = Enum.filter(results, &(&1.confidence >= 0.90))
      assert length(high_conf_results) == 0

      File.rm!(clean_file)
    end

    test "returns error for non-existent file" do
      result = Scanner.scan_file("/non/existent/file.ex")
      assert {:error, _reason} = result
    end
  end

  describe "scan_all/1" do
    test "scans multiple files", %{fixtures_path: fixtures_path} do
      {:ok, results} = Scanner.scan_all(files: [Path.join(fixtures_path, "*.ex")])
      assert is_list(results)
    end

    test "respects min_confidence filter" do
      {:ok, results} = Scanner.scan_all(min_confidence: 0.99)

      for result <- results do
        assert result.confidence >= 0.99
      end
    end

    test "respects domain filter", %{fixtures_path: fixtures_path} do
      {:ok, results} =
        Scanner.scan_all(
          files: [Path.join(fixtures_path, "*.ex")],
          domains: [:memory_safety]
        )

      for result <- results do
        assert result.pattern.domain == :memory_safety
      end
    end
  end

  describe "summary/1" do
    test "generates correct summary", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)
      summary = Scanner.summary(results)

      assert Map.has_key?(summary, :total_violations)
      assert Map.has_key?(summary, :by_severity)
      assert Map.has_key?(summary, :by_domain)
      assert Map.has_key?(summary, :fixable_count)
      assert Map.has_key?(summary, :critical_count)

      assert is_integer(summary.total_violations)
      assert is_map(summary.by_severity)
      assert is_map(summary.by_domain)
    end

    test "counts critical violations correctly", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)
      summary = Scanner.summary(results)

      critical_count =
        results
        |> Enum.filter(&(&1.pattern.severity == :critical))
        |> length()

      assert summary.critical_count == critical_count
    end
  end

  describe "format_report/1" do
    test "formats violations as text report", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)
      report = Scanner.format_report(results)

      assert is_binary(report)
      assert String.contains?(report, "CASCADE")
    end

    test "formats empty results" do
      report = Scanner.format_report([])

      assert is_binary(report)
      assert String.contains?(report, "0")
    end
  end

  describe "result structure" do
    test "scan results have correct fields", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      for result <- results do
        assert Map.has_key?(result, :file)
        assert Map.has_key?(result, :line)
        assert Map.has_key?(result, :pattern)
        assert Map.has_key?(result, :match)
        assert Map.has_key?(result, :confidence)
        assert Map.has_key?(result, :suggested_fix)

        assert is_binary(result.file)
        assert is_integer(result.line)
        assert is_map(result.pattern)
        assert is_binary(result.match)
        assert is_float(result.confidence)
      end
    end
  end
end
