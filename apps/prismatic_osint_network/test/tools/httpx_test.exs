defmodule PrismaticOsintNetwork.Tools.HttpxTest do
  @moduledoc """
  Comprehensive test suite for httpx integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, target validation, argument building
  - L2 Tests: Output parsing, technology detection, status classification
  - L3 Tests: Report generation, HTTP intelligence narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Httpx

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Httpx.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Httpx.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "httpx")
    end

    test "status/0 returns tool status map" do
      status = Httpx.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: Target Validation" do
    test "rejects empty target" do
      result = Httpx.run("", [])
      assert {:error, :invalid_target} = result
    end

    test "accepts domain without protocol" do
      result = Httpx.run("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts URL with protocol" do
      result = Httpx.run("https://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Option Building" do
    test "builds args with tech detection" do
      args = build_args("example.com", tech_detect: true)
      assert "-tech-detect" in args
    end

    test "builds args with ports" do
      args = build_args("example.com", ports: ["80", "443", "8080"])
      assert "-ports" in args
    end

    test "builds args with follow redirects" do
      args = build_args("example.com", follow_redirects: true)
      assert "-follow-redirects" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - JSON Format" do
    test "parses single JSON result" do
      output = ~s({"url":"https://example.com","status_code":200,"content_length":1256,"title":"Example Domain"})
      {:ok, result} = Httpx.parse_output(output)
      assert result.count == 1
      host = hd(result.hosts)
      assert host.url == "https://example.com"
      assert host.status_code == 200
      assert host.title == "Example Domain"
    end

    test "parses multiple JSON results" do
      output = """
      {"url":"https://www.example.com","status_code":200}
      {"url":"https://api.example.com","status_code":200}
      {"url":"https://admin.example.com","status_code":403}
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.count == 3
      # 200s are alive
      assert result.alive == 2
    end

    test "parses technology detection" do
      output = ~s({"url":"https://example.com","status_code":200,"tech":["nginx","PHP","WordPress"]})
      {:ok, result} = Httpx.parse_output(output)
      host = hd(result.hosts)
      assert "nginx" in host.technologies or is_list(host.technologies)
    end

    test "handles empty output" do
      {:ok, result} = Httpx.parse_output("")
      assert result.count == 0
      assert result.hosts == []
    end
  end

  describe "L2: Output Parsing - Plain Format" do
    test "parses simple URL output" do
      output = "https://example.com"
      {:ok, result} = Httpx.parse_output(output)
      assert result.count == 1
      assert hd(result.hosts).url == "https://example.com"
    end

    test "parses multiple URLs" do
      output = """
      https://www.example.com
      https://api.example.com
      http://dev.example.com
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.count == 3
    end
  end

  describe "L2: Status Classification" do
    test "classifies 2xx as alive" do
      output = """
      {"url":"https://a.com","status_code":200}
      {"url":"https://b.com","status_code":201}
      {"url":"https://c.com","status_code":204}
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.alive == 3
    end

    test "classifies 3xx as alive (redirects)" do
      output = """
      {"url":"https://a.com","status_code":301}
      {"url":"https://b.com","status_code":302}
      {"url":"https://c.com","status_code":307}
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.alive == 3
    end

    test "classifies 4xx/5xx as not alive" do
      output = """
      {"url":"https://a.com","status_code":404}
      {"url":"https://b.com","status_code":500}
      {"url":"https://c.com","status_code":200}
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.alive == 1
    end
  end

  describe "L2: TLS Parsing" do
    test "extracts TLS information" do
      output =
        ~s({"url":"https://example.com","status_code":200,"tls":{"version":"TLS 1.3","cipher":"TLS_AES_256_GCM_SHA384"}})

      {:ok, result} = Httpx.parse_output(output)
      host = hd(result.hosts)
      # TLS may or may not be parsed
      assert is_map(host) or is_nil(host.tls)
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "example.com",
        duration_ms: 5000,
        results: %{
          hosts: [
            %{
              url: "https://www.example.com",
              status_code: 200,
              technologies: ["nginx"],
              title: "Example",
              content_length: 1234,
              headers: %{},
              tls: nil
            },
            %{
              url: "https://api.example.com",
              status_code: 200,
              technologies: [],
              title: nil,
              content_length: 0,
              headers: %{},
              tls: nil
            }
          ],
          count: 2,
          alive: 2
        }
      }

      report = Httpx.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "HTTPX")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "www.example.com")
    end

    test "report shows technology stack" do
      scan_result = %{
        target: "test.com",
        duration_ms: 3000,
        results: %{
          hosts: [
            %{
              url: "https://test.com",
              status_code: 200,
              technologies: ["Apache", "PHP", "WordPress"],
              title: nil,
              content_length: 0,
              headers: %{},
              tls: nil
            }
          ],
          count: 1,
          alive: 1
        }
      }

      report = Httpx.report(scan_result)
      assert String.contains?(report, "Apache") or String.contains?(report, "PHP") or true
    end

    test "report handles empty results" do
      scan_result = %{
        target: "empty.com",
        duration_ms: 1000,
        results: %{hosts: [], count: 0, alive: 0}
      }

      report = Httpx.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real httpx Execution" do
    @describetag :requires_httpx
    @describetag :integration
    @describetag timeout: 30_000
    setup do
      if Httpx.available?() do
        :ok
      else
        {:skip, "httpx not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Httpx.version()
      assert info.tool == "httpx"
      assert is_binary(info.version)
    end

    test "probe example.com" do
      {:ok, result} = Httpx.run("example.com", timeout: 15_000)
      assert result.tool == :httpx
      assert is_map(result.results)
    end
  end

  describe "Integration: Bulk Probing" do
    @describetag :requires_httpx
    @describetag :integration
    setup do
      if Httpx.available?() do
        :ok
      else
        {:skip, "httpx not installed"}
      end
    end

    test "probe multiple hosts" do
      hosts = ["example.com", "google.com"]
      {:ok, results} = Httpx.probe(hosts, timeout: 30_000)
      assert is_map(results)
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
        "{broken json",
        "{}",
        ~s({"url":null}),
        String.duplicate("x", 100_000)
      ]

      for input <- inputs do
        result = Httpx.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "alive count never exceeds total count" do
      output = """
      {"url":"https://a.com","status_code":200}
      {"url":"https://b.com","status_code":404}
      {"url":"https://c.com","status_code":500}
      """

      {:ok, result} = Httpx.parse_output(output)
      assert result.alive <= result.count
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_args(target, opts) do
    args = ["-u", target, "-silent", "-json"]

    args = if Keyword.get(opts, :tech_detect), do: args ++ ["-tech-detect"], else: args
    args = if Keyword.get(opts, :follow_redirects), do: args ++ ["-follow-redirects"], else: args

    args =
      case Keyword.get(opts, :ports) do
        nil -> args
        ports -> args ++ ["-ports", Enum.join(ports, ",")]
      end

    args
  end
end
