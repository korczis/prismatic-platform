defmodule PrismaticOsintSources.Bench.OsintAdaptersBench do
  @moduledoc """
  Benchee benchmarks for OSINT adapters.

  Run with:
    MIX_ENV=test mix run apps/prismatic_osint_sources/bench/osint_adapters_bench.exs

  Or use mix task:
    mix benchmark.osint
  """

  alias PrismaticOsintSources.Adapters.Global.{
    Shodan,
    Censys,
    VirusTotal,
    HIBP,
    Hunter,
    SecurityTrails,
    GreyNoise,
    URLScan,
    Dehashed,
    IntelligenceX
  }

  alias PrismaticOsintCore.Schemas.Finding

  # Test data
  @test_ip "8.8.8.8"
  @test_domain "example.com"
  @test_email "test@example.com"
  @test_hash "d41d8cd98f00b204e9800998ecf8427e"
  @test_url "https://example.com"

  # Initialize adapters with test keys
  @shodan_state %{api_key: "test-key", base_url: "https://api.shodan.io", timeout: 30_000}
  @censys_state %{api_id: "test-id", api_secret: "test-secret", base_url: "https://search.censys.io/api", timeout: 30_000}
  @virustotal_state %{api_key: "test-key", base_url: "https://www.virustotal.com/api/v3", timeout: 30_000}
  @hibp_state %{api_key: "test-key", base_url: "https://haveibeenpwned.com/api/v3", password_api_url: "https://api.pwnedpasswords.com", timeout: 30_000}
  @hunter_state %{api_key: "test-key", base_url: "https://api.hunter.io/v2", timeout: 30_000}
  @securitytrails_state %{api_key: "test-key", base_url: "https://api.securitytrails.com/v1", timeout: 30_000}
  @greynoise_state %{api_key: "test-key", base_url: "https://api.greynoise.io", timeout: 30_000}
  @urlscan_state %{api_key: "test-key", base_url: "https://urlscan.io/api/v1", timeout: 60_000}
  @dehashed_state %{api_key: "test-key", email: "test@example.com", base_url: "https://api.dehashed.com", timeout: 30_000}
  @intelligencex_state %{api_key: "test-key", base_url: "https://2.intelx.io", timeout: 60_000}

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("🔬 OSINT ADAPTERS BENCHMARK SUITE")
    IO.puts(String.duplicate("=", 80) <> "\n")

    run_initialization_benchmarks()
    run_finding_generation_benchmarks()
    run_validation_benchmarks()
    run_query_type_detection_benchmarks()
    run_risk_assessment_benchmarks()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("✅ BENCHMARK SUITE COMPLETE")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end

  defp run_initialization_benchmarks do
    IO.puts("\n📊 Adapter Initialization Benchmarks\n")

    Benchee.run(
      %{
        "Shodan.init/1" => fn -> Shodan.init(api_key: "test-key") end,
        "Censys.init/1" => fn -> Censys.init(api_id: "id", api_secret: "secret") end,
        "VirusTotal.init/1" => fn -> VirusTotal.init(api_key: "test-key") end,
        "HIBP.init/1" => fn -> HIBP.init(api_key: "test-key") end,
        "Hunter.init/1" => fn -> Hunter.init(api_key: "test-key") end,
        "SecurityTrails.init/1" => fn -> SecurityTrails.init(api_key: "test-key") end,
        "GreyNoise.init/1" => fn -> GreyNoise.init(api_key: "test-key") end,
        "URLScan.init/1" => fn -> URLScan.init(api_key: "test-key") end,
        "Dehashed.init/1" => fn -> Dehashed.init(api_key: "key", email: "test@example.com") end,
        "IntelligenceX.init/1" => fn -> IntelligenceX.init(api_key: "test-key") end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_finding_generation_benchmarks do
    IO.puts("\n📊 Finding Generation Benchmarks\n")

    Benchee.run(
      %{
        "Finding.new/1 (minimal)" => fn ->
          Finding.new(
            title: "Test Finding",
            category: :technical,
            risk_level: :low,
            confidence: 0.5,
            source_type: :tech_analysis
          )
        end,
        "Finding.new/1 (full)" => fn ->
          Finding.new(
            title: "Full Finding",
            snippet: "This is a detailed snippet with more text",
            category: :technical,
            risk_level: :high,
            confidence: 0.95,
            source_type: :tech_analysis,
            source_ref: "https://example.com/finding/123",
            metadata: %{
              provider: "test",
              ip: "192.168.1.1",
              port: 443,
              service: "HTTPS",
              version: "1.1",
              extra_data: Enum.map(1..10, &{:"key_#{&1}", "value_#{&1}"}) |> Map.new()
            }
          )
        end,
        "Finding.valid?/1" => fn ->
          finding = Finding.new(
            title: "Test",
            category: :technical,
            risk_level: :low,
            confidence: 0.5,
            source_type: :tech_analysis
          )
          Finding.valid?(finding)
        end,
        "Finding.to_map/1" => fn ->
          finding = Finding.new(
            title: "Test",
            category: :technical,
            risk_level: :low,
            confidence: 0.5,
            source_type: :tech_analysis
          )
          Finding.to_map(finding)
        end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_validation_benchmarks do
    IO.puts("\n📊 Input Validation Benchmarks\n")

    Benchee.run(
      %{
        "IPv4 validation (valid)" => fn ->
          :inet.parse_address(~c"192.168.1.1")
        end,
        "IPv4 validation (invalid)" => fn ->
          :inet.parse_address(~c"not-an-ip")
        end,
        "IPv6 validation" => fn ->
          :inet.parse_address(~c"2001:0db8:85a3:0000:0000:8a2e:0370:7334")
        end,
        "Email regex validation" => fn ->
          String.match?("test@example.com", ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
        end,
        "Domain regex validation" => fn ->
          String.match?("example.com", ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
        end,
        "MD5 hash validation" => fn ->
          String.match?("d41d8cd98f00b204e9800998ecf8427e", ~r/^[a-fA-F0-9]{32}$/)
        end,
        "SHA256 hash validation" => fn ->
          String.match?("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", ~r/^[a-fA-F0-9]{64}$/)
        end,
        "URL validation" => fn ->
          String.starts_with?("https://example.com", "http")
        end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_query_type_detection_benchmarks do
    IO.puts("\n📊 Query Type Detection Benchmarks\n")

    Benchee.run(
      %{
        "Detect IP address" => fn ->
          cond do
            valid_ip?(@test_ip) -> {:ip, @test_ip}
            valid_domain?(@test_ip) -> {:domain, @test_ip}
            true -> {:query, @test_ip}
          end
        end,
        "Detect domain" => fn ->
          cond do
            valid_ip?(@test_domain) -> {:ip, @test_domain}
            valid_domain?(@test_domain) -> {:domain, @test_domain}
            true -> {:query, @test_domain}
          end
        end,
        "Detect email" => fn ->
          cond do
            valid_email?(@test_email) -> {:email, @test_email}
            valid_domain?(@test_email) -> {:domain, @test_email}
            true -> {:query, @test_email}
          end
        end,
        "Detect hash (MD5)" => fn ->
          cond do
            valid_hash?(@test_hash) -> {:hash, @test_hash}
            true -> {:query, @test_hash}
          end
        end,
        "Detect URL" => fn ->
          cond do
            valid_url?(@test_url) -> {:url, @test_url}
            valid_domain?(@test_url) -> {:domain, @test_url}
            true -> {:query, @test_url}
          end
        end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  defp run_risk_assessment_benchmarks do
    IO.puts("\n📊 Risk Assessment Benchmarks\n")

    # Sample data for risk assessment
    host_data_low = %{"ports" => [80, 443], "vulns" => []}
    host_data_medium = %{"ports" => [22, 80, 443], "vulns" => []}
    host_data_high = %{"ports" => [21, 23, 80, 443], "vulns" => ["CVE-2021-1234"]}
    host_data_critical = %{"ports" => [21, 23, 3306, 5432], "vulns" => ["CVE-2021-1", "CVE-2021-2", "CVE-2021-3", "CVE-2021-4", "CVE-2021-5", "CVE-2021-6"]}

    Benchee.run(
      %{
        "Risk assessment (low)" => fn ->
          assess_host_risk(host_data_low)
        end,
        "Risk assessment (medium)" => fn ->
          assess_host_risk(host_data_medium)
        end,
        "Risk assessment (high)" => fn ->
          assess_host_risk(host_data_high)
        end,
        "Risk assessment (critical)" => fn ->
          assess_host_risk(host_data_critical)
        end,
        "Dangerous port check" => fn ->
          Enum.any?([21, 23, 80, 443, 3306], &dangerous_port?/1)
        end,
        "Vulnerability count check" => fn ->
          vulns = ["CVE-1", "CVE-2", "CVE-3", "CVE-4", "CVE-5"]
          length(vulns) > 3
        end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # Helper functions for benchmarks

  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{40}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{64}$/)
  end

  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  defp assess_host_risk(data) do
    vulns = Map.get(data, "vulns", [])
    ports = Map.get(data, "ports", [])

    cond do
      length(vulns) > 5 -> :critical
      length(vulns) > 0 -> :high
      Enum.any?(ports, &dangerous_port?/1) -> :medium
      true -> :low
    end
  end

  defp dangerous_port?(port) do
    port in [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27017]
  end
end

# Run the benchmarks
PrismaticOsintSources.Bench.OsintAdaptersBench.run()
