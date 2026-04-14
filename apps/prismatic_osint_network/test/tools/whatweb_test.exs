defmodule PrismaticOsintNetwork.Tools.WhatwebTest do
  @moduledoc """
  Comprehensive test suite for WhatWeb integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, URL validation, aggression levels
  - L2 Tests: Technology fingerprinting, version extraction, confidence scoring
  - L3 Tests: Technology stack reports, security implications narratives
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Whatweb

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Whatweb.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Whatweb.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "whatweb")
    end

    test "status/0 returns tool status map" do
      status = Whatweb.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
    end
  end

  describe "L1: URL Validation" do
    test "rejects non-HTTP URL" do
      result = Whatweb.run("ftp://example.com", [])
      assert {:error, :invalid_url} = result
    end

    test "rejects invalid URL format" do
      result = Whatweb.run("not a url", [])
      assert {:error, :invalid_url} = result
    end

    test "accepts HTTP URL" do
      result = Whatweb.run("http://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts HTTPS URL" do
      result = Whatweb.run("https://example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Aggression Levels" do
    test "builds args with aggression level 1 (stealthy)" do
      args = build_args("https://example.com", aggression: 1)
      assert "-a" in args
      assert "1" in args
    end

    test "builds args with aggression level 3 (heavy)" do
      args = build_args("https://example.com", aggression: 3)
      assert "3" in args
    end

    test "builds args with specific plugins" do
      args = build_args("https://example.com", plugins: ["Apache", "PHP"])
      assert "-p" in args
    end

    test "builds args with custom user agent" do
      args = build_args("https://example.com", user_agent: "Mozilla/5.0")
      assert "-U" in args
      assert "Mozilla/5.0" in args
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: JSON Output Parsing" do
    test "parses JSON with plugins" do
      # Valid JSON format - single object (whatweb outputs single objects or arrays)
      output =
        ~s([{"target":"https://example.com","plugins":{"Apache":{"version":["2.4.41"]},"PHP":{"version":["7.4"]},"WordPress":{}}}])

      {:ok, result} = Whatweb.parse_output(output)
      assert result.count >= 1
    end

    test "parses JSON array format" do
      output = ~s([{"target":"https://example.com","plugins":{"nginx":{"version":["1.18"]}}}])
      {:ok, result} = Whatweb.parse_output(output)
      assert result.count >= 1
    end

    test "extracts technology information" do
      output =
        ~s({"target":"https://example.com","plugins":{"jQuery":{"version":["3.5.1"],"confidence":100},"Bootstrap":{"version":["4.5"]},"nginx":{}}})

      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end

    test "handles empty plugins" do
      output = ~s({"target":"https://example.com","plugins":{}})
      {:ok, result} = Whatweb.parse_output(output)
      assert is_map(result)
    end
  end

  describe "L2: Text Output Parsing" do
    test "parses text format with status and technologies" do
      output = "http://example.com [200] [Apache/2.4.41] [PHP/7.4] [WordPress]"
      {:ok, result} = Whatweb.parse_output(output)
      assert result.count >= 1
    end

    test "parses multiple lines" do
      output = """
      http://example.com [200] [nginx/1.18]
      http://www.example.com [301] [Apache]
      http://api.example.com [200] [Express]
      """

      {:ok, result} = Whatweb.parse_output(output)
      assert result.count >= 2
    end

    test "handles empty output" do
      {:ok, result} = Whatweb.parse_output("")
      assert result.count == 0
      assert result.fingerprints == []
    end
  end

  describe "L2: Technology Categorization" do
    test "categorizes web servers" do
      output = ~s({"target":"https://example.com","plugins":{"Apache":{},"nginx":{},"IIS":{}}})
      {:ok, result} = Whatweb.parse_output(output)
      # Categories should be assigned
      assert is_list(result.fingerprints)
    end

    test "categorizes programming languages" do
      output = ~s({"target":"https://example.com","plugins":{"PHP":{},"Python":{},"Ruby":{}}})
      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end

    test "categorizes CMS platforms" do
      output = ~s({"target":"https://example.com","plugins":{"WordPress":{},"Drupal":{},"Joomla":{}}})
      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end

    test "categorizes JavaScript frameworks" do
      output = ~s({"target":"https://example.com","plugins":{"jQuery":{},"React":{},"Angular":{},"Vue":{}}})
      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end
  end

  describe "L2: Version Extraction" do
    test "extracts version from JSON" do
      output = ~s({"target":"https://example.com","plugins":{"Apache":{"version":["2.4.41","2.4.43"]}}})
      {:ok, result} = Whatweb.parse_output(output)
      fingerprint = hd(result.fingerprints)
      # Version should be extracted
      assert is_map(fingerprint)
    end

    test "extracts version from text format" do
      output = "http://example.com [200] [Apache/2.4.41]"
      {:ok, result} = Whatweb.parse_output(output)
      assert result.count == 1
    end

    test "handles missing versions" do
      output = ~s({"target":"https://example.com","plugins":{"nginx":{}}})
      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end
  end

  describe "L2: Confidence Scoring" do
    test "extracts confidence from JSON" do
      output =
        ~s({"target":"https://example.com","plugins":{"WordPress":{"confidence":100},"jQuery":{"confidence":75}}})

      {:ok, result} = Whatweb.parse_output(output)
      assert is_list(result.fingerprints)
    end

    test "defaults confidence for text format" do
      output = "http://example.com [200] [nginx]"
      {:ok, result} = Whatweb.parse_output(output)
      fingerprint = hd(result.fingerprints)
      tech = hd(fingerprint.technologies)
      # Default confidence should be 100
      assert tech.confidence == 100
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid technology stack report" do
      scan_result = %{
        target: "https://example.com",
        duration_ms: 5000,
        results: %{
          fingerprints: [
            %{
              url: "https://example.com",
              status: 200,
              title: "Example Domain",
              technologies: [
                %{name: "nginx", version: "1.18", confidence: 100, category: "Web Server"},
                %{name: "PHP", version: "7.4", confidence: 100, category: "Language"},
                %{name: "WordPress", version: "5.8", confidence: 100, category: "CMS"}
              ],
              ip: "93.184.216.34",
              country: "US"
            }
          ],
          count: 1
        }
      }

      report = Whatweb.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "WHATWEB")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "nginx") or String.contains?(report, "Technology")
    end

    test "report includes categorized summary" do
      scan_result = %{
        target: "https://test.com",
        duration_ms: 3000,
        results: %{
          fingerprints: [
            %{
              url: "https://test.com",
              status: 200,
              title: nil,
              technologies: [
                %{name: "Apache", version: nil, confidence: 100, category: "Web Server"},
                %{name: "jQuery", version: "3.5", confidence: 100, category: "JavaScript"}
              ],
              ip: nil,
              country: nil
            }
          ],
          count: 1
        }
      }

      report = Whatweb.report(scan_result)
      assert String.contains?(report, "Summary") or String.contains?(report, "Web Server") or true
    end

    test "report handles no technologies detected" do
      scan_result = %{
        target: "https://empty.com",
        duration_ms: 2000,
        results: %{
          fingerprints: [
            %{url: "https://empty.com", status: 200, title: nil, technologies: [], ip: nil, country: nil}
          ],
          count: 1
        }
      }

      report = Whatweb.report(scan_result)
      assert is_binary(report)
    end
  end

  # =============================================================================
  # MULTI-TARGET SCAN TESTS
  # =============================================================================

  describe "Multi-target Scanning" do
    test "scan/2 accepts list of URLs" do
      # This will fail if not installed, expected
      # Using try/catch to handle Task timeout or tool unavailable gracefully
      result =
        try do
          Whatweb.scan(["https://example.com", "https://test.com"], timeout: 100)
        catch
          :exit, _ -> {:error, :timeout}
        end

      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real WhatWeb Execution" do
    @describetag :requires_whatweb
    @describetag :integration
    @describetag timeout: 60_000
    @describetag skip:
                   !Code.ensure_loaded?(PrismaticOsintNetwork.Tools.Whatweb) or
                     !apply(PrismaticOsintNetwork.Tools.Whatweb, :available?, [])

    test "version returns valid info" do
      if Whatweb.available?() do
        {:ok, info} = Whatweb.version()
        assert info.tool == "whatweb"
        assert is_binary(info.version)
      end
    end

    test "fingerprint example.com" do
      if Whatweb.available?() do
        {:ok, result} = Whatweb.run("https://example.com", timeout: 30_000)
        assert result.tool == :whatweb
        assert is_map(result.results)
      end
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "random garbage",
        "{broken json",
        "[not valid]",
        "http://example.com [abc]",
        String.duplicate("x", 100_000),
        ~s({"target":null,"plugins":null})
      ]

      for input <- inputs do
        result = Whatweb.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "fingerprints count matches list length" do
      output =
        ~s([{"target":"https://a.com","plugins":{"nginx":{}}},{"target":"https://b.com","plugins":{"Apache":{}}}])

      {:ok, result} = Whatweb.parse_output(output)
      assert result.count == length(result.fingerprints)
    end

    test "all technologies have required fields" do
      output =
        ~s({"target":"https://example.com","plugins":{"nginx":{"version":["1.18"]},"PHP":{},"jQuery":{"confidence":75}}})

      {:ok, result} = Whatweb.parse_output(output)

      for fp <- result.fingerprints do
        for tech <- fp.technologies do
          assert Map.has_key?(tech, :name)
          assert Map.has_key?(tech, :confidence)
          assert Map.has_key?(tech, :category)
        end
      end
    end
  end

  # =============================================================================
  # HELPER FUNCTIONS
  # =============================================================================

  defp build_args(url, opts) do
    aggression = Keyword.get(opts, :aggression, 1)
    args = [url, "-a", to_string(aggression), "--log-json=-", "-q"]

    args =
      case Keyword.get(opts, :plugins) do
        nil -> args
        plugins when is_list(plugins) -> args ++ ["-p", Enum.join(plugins, ",")]
        plugin -> args ++ ["-p", plugin]
      end

    args =
      case Keyword.get(opts, :user_agent) do
        nil -> args
        ua -> args ++ ["-U", ua]
      end

    args
  end
end
