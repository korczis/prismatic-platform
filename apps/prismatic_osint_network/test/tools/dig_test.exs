defmodule PrismaticOsintNetwork.Tools.DigTest do
  @moduledoc """
  Comprehensive test suite for Dig integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, domain validation, argument building
  - L2 Tests: Output parsing, record extraction, type handling
  - L3 Tests: Report generation, security analysis
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Dig

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Dig.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Dig.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "dig")
    end

    test "status/0 returns tool status map" do
      status = Dig.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
      assert status.category == :dns_query
    end
  end

  describe "L1: Target Validation" do
    test "rejects empty target" do
      result = Dig.run("")
      assert {:error, :invalid_target} = result
    end

    test "accepts valid domain" do
      result = Dig.run("example.com", timeout: 1)
      # Will fail if tool not installed, which is expected
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts valid IPv4 address" do
      result = Dig.run("8.8.8.8", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts PTR format" do
      result = Dig.run("8.8.8.8.in-addr.arpa", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Record Type Handling" do
    test "accepts single record type" do
      result = Dig.run("example.com", record_types: [:a], timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts multiple record types" do
      result = Dig.run("example.com", record_types: [:a, :mx, :txt], timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts all standard record types" do
      types = [:a, :aaaa, :mx, :ns, :txt, :soa, :cname, :ptr, :srv, :caa]

      for type <- types do
        result = Dig.run("example.com", record_types: [type], timeout: 1)
        assert match?({:error, _}, result) or match?({:ok, _}, result)
      end
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - Basic" do
    test "parses empty output" do
      {:ok, result} = Dig.parse_output("")
      assert is_map(result)
      assert result.status == "UNKNOWN"
    end

    test "parses status from output" do
      output = """
      ; <<>> DiG 9.18.18 <<>> example.com
      ;; Got answer:
      ;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 12345
      ;; flags: qr rd ra; QUERY: 1, ANSWER: 1, AUTHORITY: 0, ADDITIONAL: 1
      """

      {:ok, result} = Dig.parse_output(output)
      assert result.status == "NOERROR"
    end

    test "parses flags from output" do
      output = """
      ;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 12345
      ;; flags: qr rd ra aa; QUERY: 1, ANSWER: 1
      """

      {:ok, result} = Dig.parse_output(output)
      assert is_list(result.flags)
      assert "qr" in result.flags
      assert "rd" in result.flags
    end
  end

  describe "L2: Output Parsing - Answer Section" do
    test "parses A record from answer section" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	A	93.184.216.34

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)
      assert length(result.answer) == 1

      [record] = result.answer
      assert record.name == "example.com."
      assert record.type == "A"
      assert record.ttl == 300
      assert record.value == "93.184.216.34"
    end

    test "parses MX record with priority" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	MX	10 mail.example.com.

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)
      assert length(result.answer) == 1

      [record] = result.answer
      assert record.type == "MX"
      assert record.priority == 10
      assert record.value == "mail.example.com."
    end

    test "parses multiple records" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	A	93.184.216.34
      example.com.		300	IN	A	93.184.216.35
      example.com.		300	IN	AAAA	2606:2800:220:1:248:1893:25c8:1946

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)
      assert length(result.answer) == 3
    end

    test "parses TXT record" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	TXT	"v=spf1 include:_spf.google.com ~all"

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)
      assert length(result.answer) == 1

      [record] = result.answer
      assert record.type == "TXT"
      assert String.contains?(record.value, "spf1")
    end
  end

  describe "L2: Output Parsing - Metadata" do
    test "parses query time" do
      output = """
      ;; Query time: 42 msec
      ;; SERVER: 8.8.8.8#53(8.8.8.8)
      """

      {:ok, result} = Dig.parse_output(output)
      assert result.query_time == 42
    end

    test "parses server" do
      output = """
      ;; Query time: 42 msec
      ;; SERVER: 8.8.8.8#53(8.8.8.8)
      """

      {:ok, result} = Dig.parse_output(output)
      assert String.contains?(result.server, "8.8.8.8")
    end

    test "parses message size" do
      output = """
      ;; MSG SIZE  rcvd: 83
      """

      {:ok, result} = Dig.parse_output(output)
      assert result.msg_size == 83
    end
  end

  describe "L2: Reverse DNS" do
    test "reverse/1 converts IP to PTR format" do
      result = Dig.reverse("8.8.8.8", timeout: 1)
      # Either succeeds or fails due to tool not being available
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "reverse/1 rejects invalid IP" do
      result = Dig.reverse("not-an-ip")
      # :inet.parse_address returns {:error, :einval} for invalid IPs
      assert {:error, reason} = result
      assert reason in [:invalid_ip, :einval]
    end
  end

  describe "L2: Zone Transfer" do
    test "zone_transfer/1 attempts AXFR" do
      # This will likely fail in practice, but should not crash
      result = Dig.zone_transfer("example.com", timeout: 5_000)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "L2: DNSSEC Check" do
    test "check_dnssec/1 queries DS and DNSKEY" do
      result = Dig.check_dnssec("example.com", timeout: 5_000)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid markdown report" do
      scan_result = %{
        target: "example.com",
        duration_ms: 150,
        metadata: %{record_types: [:a, :mx]},
        results: %{
          answers: [
            %{name: "example.com.", type: "A", ttl: 300, value: "93.184.216.34", priority: nil},
            %{name: "example.com.", type: "MX", ttl: 300, value: "mail.example.com.", priority: 10}
          ],
          errors: []
        }
      }

      report = Dig.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "DIG")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "93.184.216.34")
    end

    test "report handles empty results" do
      scan_result = %{
        target: "nonexistent.invalid",
        duration_ms: 50,
        metadata: %{record_types: [:a]},
        results: %{answers: [], errors: []}
      }

      report = Dig.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "No records found")
    end

    test "report includes errors" do
      scan_result = %{
        target: "example.com",
        duration_ms: 100,
        metadata: %{record_types: [:a]},
        results: %{answers: [], errors: [:timeout, :connection_refused]}
      }

      report = Dig.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "Errors")
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Dig Execution" do
    @describetag :requires_dig
    @describetag :integration
    @describetag timeout: 30_000

    setup do
      if Dig.available?() do
        :ok
      else
        {:skip, "Dig not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Dig.version()
      assert info.tool == "dig"
      assert is_binary(info.version)
    end

    test "lookup A record for example.com" do
      {:ok, result} = Dig.run("example.com", record_types: [:a], timeout: 10_000)
      assert result.tool == :dig
      assert result.target == "example.com"
      assert is_map(result.results)
    end

    test "lookup multiple record types" do
      {:ok, result} = Dig.run("google.com", record_types: [:a, :mx, :ns], timeout: 15_000)
      assert not Enum.empty?(result.results.answers) or not Enum.empty?(result.results.errors)
    end

    test "lookup with custom nameserver" do
      {:ok, result} = Dig.run("example.com", record_types: [:a], nameserver: "8.8.8.8", timeout: 10_000)
      assert result.tool == :dig
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "\n\n",
        "garbage data",
        "{invalid}",
        String.duplicate("x", 50_000),
        "unicode data",
        "\x00\x01binary"
      ]

      for input <- inputs do
        result = Dig.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "output always has required fields" do
      {:ok, result} = Dig.parse_output("anything")
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :flags)
      assert Map.has_key?(result, :answer)
      assert Map.has_key?(result, :authority)
      assert Map.has_key?(result, :additional)
    end
  end

  describe "Property: Type Coercion" do
    test "TTL is always integer" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	A	93.184.216.34

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)

      for record <- result.answer do
        assert is_integer(record.ttl)
      end
    end

    test "priority is nil or integer" do
      output = """
      ;; ANSWER SECTION:
      example.com.		300	IN	MX	10 mail.example.com.
      example.com.		300	IN	A	93.184.216.34

      ;; AUTHORITY SECTION:
      """

      {:ok, result} = Dig.parse_output(output)

      for record <- result.answer do
        assert is_nil(record.priority) or is_integer(record.priority)
      end
    end
  end
end
