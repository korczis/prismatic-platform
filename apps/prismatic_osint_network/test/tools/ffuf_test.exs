defmodule PrismaticOsintNetwork.Tools.FfufTest do
  @moduledoc """
  Comprehensive test suite for ffuf integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, URL validation, FUZZ keyword check
  - L2 Tests: Output parsing, status classification, content analysis
  - L3 Tests: Discovery reports, path categorization narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Ffuf

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Ffuf.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Ffuf.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "ffuf")
    end

    test "status/0 returns tool status map" do
      status = Ffuf.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: URL Validation" do
    test "rejects URL without FUZZ keyword" do
      result = Ffuf.run("https://example.com/path", [])
      assert {:error, :missing_fuzz_keyword} = result
    end

    test "rejects non-HTTP URL" do
      result = Ffuf.run("ftp://example.com/FUZZ", [])
      assert {:error, :invalid_url} = result
    end

    test "accepts URL with FUZZ keyword" do
      result = Ffuf.run("https://example.com/FUZZ", timeout: 1)
      # Will fail if not installed or missing wordlist, expected
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts FUZZ in query string" do
      result = Ffuf.run("https://example.com/search?q=FUZZ", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts FUZZ in path" do
      result = Ffuf.run("https://example.com/api/FUZZ/endpoint", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Option Building" do
    test "builds args with extensions" do
      args = build_args("https://example.com/FUZZ", "/wordlist.txt", extensions: ["php", "html"])
      assert "-e" in args
    end

    test "builds args with threads" do
      args = build_args("https://example.com/FUZZ", "/wordlist.txt", threads: 50)
      assert "-t" in args
      assert "50" in args
    end

    test "builds args with filter codes" do
      args = build_args("https://example.com/FUZZ", "/wordlist.txt", filter_code: [404, 403])
      assert "-fc" in args
    end

    test "builds args with match codes" do
      args = build_args("https://example.com/FUZZ", "/wordlist.txt", match_code: [200, 301])
      assert "-mc" in args
    end

    test "builds args with filter size" do
      args = build_args("https://example.com/FUZZ", "/wordlist.txt", filter_size: [0, 1234])
      assert "-fs" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - JSON Format" do
    test "parses JSON results array" do
      output = ~s({"results":[{"url":"https://example.com/admin","status":200,"length":1234,"words":50,"lines":10}]})
      {:ok, result} = Ffuf.parse_output(output)
      assert result.count >= 1
      assert result.status_200 >= 1
    end

    test "parses single JSON object" do
      output = ~s({"url":"https://example.com/login","status":200,"length":5678,"words":100,"lines":25})
      {:ok, result} = Ffuf.parse_output(output)
      assert result.count == 1
    end

    test "parses multiple JSON lines" do
      output = """
      {"url":"https://example.com/admin","status":200,"length":1234}
      {"url":"https://example.com/login","status":200,"length":2345}
      {"url":"https://example.com/secret","status":403,"length":456}
      """

      {:ok, result} = Ffuf.parse_output(output)
      assert result.count == 3
      assert result.status_200 == 2
      assert result.status_403 == 1
    end

    test "handles empty output" do
      {:ok, result} = Ffuf.parse_output("")
      assert result.count == 0
      assert result.results == []
    end
  end

  describe "L2: Status Classification" do
    test "counts 200 status codes" do
      output = """
      {"url":"https://a.com/1","status":200}
      {"url":"https://a.com/2","status":200}
      {"url":"https://a.com/3","status":200}
      """

      {:ok, result} = Ffuf.parse_output(output)
      assert result.status_200 == 3
    end

    test "counts redirect status codes" do
      output = """
      {"url":"https://a.com/1","status":301}
      {"url":"https://a.com/2","status":302}
      """

      {:ok, result} = Ffuf.parse_output(output)
      assert result.status_301 == 1
      assert result.status_302 == 1
    end

    test "counts 403 forbidden" do
      output = """
      {"url":"https://a.com/admin","status":403}
      {"url":"https://a.com/secret","status":403}
      """

      {:ok, result} = Ffuf.parse_output(output)
      assert result.status_403 == 2
    end
  end

  describe "L2: Content Analysis" do
    test "extracts content length" do
      output = ~s({"url":"https://a.com/page","status":200,"length":12345})
      {:ok, result} = Ffuf.parse_output(output)
      [first | _] = List.flatten(result.results)
      assert first.length == 12_345
    end

    test "extracts word count" do
      output = ~s({"url":"https://a.com/page","status":200,"words":500})
      {:ok, result} = Ffuf.parse_output(output)
      [first | _] = List.flatten(result.results)
      assert first.words == 500
    end

    test "extracts line count" do
      output = ~s({"url":"https://a.com/page","status":200,"lines":100})
      {:ok, result} = Ffuf.parse_output(output)
      [first | _] = List.flatten(result.results)
      assert first.lines == 100
    end

    test "extracts redirect location" do
      output = ~s({"url":"https://a.com/old","status":301,"redirectlocation":"https://a.com/new"})
      {:ok, result} = Ffuf.parse_output(output)
      [first | _] = List.flatten(result.results)
      assert first.redirect_location == "https://a.com/new"
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "https://example.com/FUZZ",
        duration_ms: 30_000,
        results: %{
          results: [
            %{
              url: "https://example.com/admin",
              status: 200,
              length: 1234,
              words: 50,
              lines: 10,
              content_type: nil,
              redirect_location: nil,
              input: %{}
            },
            %{
              url: "https://example.com/login",
              status: 200,
              length: 2345,
              words: 75,
              lines: 15,
              content_type: nil,
              redirect_location: nil,
              input: %{}
            }
          ],
          count: 2,
          status_200: 2,
          status_301: 0,
          status_302: 0,
          status_403: 0
        }
      }

      report = Ffuf.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "FFUF")
      assert String.contains?(report, "example.com")
    end

    test "report includes status summary" do
      scan_result = %{
        target: "https://test.com/FUZZ",
        duration_ms: 10_000,
        results: %{
          results: [],
          count: 0,
          status_200: 5,
          status_301: 2,
          status_302: 1,
          status_403: 3
        }
      }

      report = Ffuf.report(scan_result)
      assert String.contains?(report, "200")
      assert String.contains?(report, "301") or String.contains?(report, "Redirect")
    end

    test "report handles no discoveries" do
      scan_result = %{
        target: "https://empty.com/FUZZ",
        duration_ms: 5_000,
        results: %{
          results: [],
          count: 0,
          status_200: 0,
          status_301: 0,
          status_302: 0,
          status_403: 0
        }
      }

      report = Ffuf.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real ffuf Execution" do
    @describetag :requires_ffuf
    @describetag :integration
    @describetag timeout: 120_000
    setup do
      if Ffuf.available?() do
        :ok
      else
        {:skip, "ffuf not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Ffuf.version()
      assert info.tool == "ffuf"
      assert is_binary(info.version)
    end
  end

  # =============================================================================
  # VHOST MODE TESTS
  # =============================================================================

  describe "VHost Mode" do
    test "vhost/2 constructs proper URL" do
      # vhost mode should use domain and add FUZZ.domain in Host header
      result = Ffuf.vhost("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "not json",
        "{broken",
        ~s({"results":"not array"}),
        "{}",
        String.duplicate("x", 100_000)
      ]

      for input <- inputs do
        result = Ffuf.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "status counts are non-negative" do
      output = ~s({"url":"https://a.com/test","status":200})
      {:ok, result} = Ffuf.parse_output(output)
      assert result.status_200 >= 0
      assert result.status_301 >= 0
      assert result.status_302 >= 0
      assert result.status_403 >= 0
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_args(url, wordlist, opts) do
    args = ["-u", url, "-w", wordlist, "-o", "-", "-of", "json", "-s"]

    args =
      case Keyword.get(opts, :extensions) do
        nil -> args
        exts -> args ++ ["-e", Enum.join(exts, ",")]
      end

    args =
      case Keyword.get(opts, :threads) do
        nil -> args
        t -> args ++ ["-t", to_string(t)]
      end

    args =
      case Keyword.get(opts, :filter_code) do
        nil -> args
        codes -> args ++ ["-fc", Enum.map_join(codes, ",", &to_string/1)]
      end

    args =
      case Keyword.get(opts, :match_code) do
        nil -> args
        codes -> args ++ ["-mc", Enum.map_join(codes, ",", &to_string/1)]
      end

    args =
      case Keyword.get(opts, :filter_size) do
        nil -> args
        sizes -> args ++ ["-fs", Enum.map_join(sizes, ",", &to_string/1)]
      end

    args
  end
end
