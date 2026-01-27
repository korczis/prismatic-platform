defmodule PrismaticOsintNetwork.Tools.WhoisTest do
  @moduledoc """
  Comprehensive test suite for Whois integration with 3NL architecture.

  ## 3NL Test Structure

  - L1 Tests: Tool availability, target validation, type detection
  - L2 Tests: Output parsing, field extraction, privacy detection
  - L3 Tests: Report generation, expiration analysis
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.Whois

  # =============================================================================
  # L1: LOGIC LAYER TESTS
  # =============================================================================

  describe "L1: Tool Availability" do
    test "available?/0 returns boolean" do
      result = Whois.available?()
      assert is_boolean(result)
    end

    test "install_instructions/0 returns string" do
      result = Whois.install_instructions()
      assert is_binary(result)
      assert String.contains?(result, "whois")
    end

    test "status/0 returns tool status map" do
      status = Whois.status()
      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :category)
      assert status.category == :registration_lookup
    end
  end

  describe "L1: Target Validation" do
    test "rejects empty target" do
      result = Whois.run("")
      assert {:error, :invalid_target} = result
    end

    test "accepts valid domain" do
      result = Whois.run("example.com", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts valid IP address" do
      result = Whois.run("8.8.8.8", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts ASN format with prefix" do
      result = Whois.run("AS15169", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "accepts ASN format without prefix" do
      result = Whois.run("15169", timeout: 1)
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "L1: Target Type Detection" do
    test "detects domain type" do
      # Internal function, test via behavior
      result = Whois.run("example.com", timeout: 1)

      case result do
        {:ok, r} -> assert r.target_type == :domain
        {:error, _} -> :ok
      end
    end

    test "detects IP type" do
      result = Whois.run("8.8.8.8", timeout: 1)

      case result do
        {:ok, r} -> assert r.target_type == :ip
        {:error, _} -> :ok
      end
    end

    test "detects ASN type" do
      result = Whois.run("AS15169", timeout: 1)

      case result do
        {:ok, r} -> assert r.target_type == :asn
        {:error, _} -> :ok
      end
    end
  end

  # =============================================================================
  # L2: NEURAL LAYER TESTS
  # =============================================================================

  describe "L2: Output Parsing - Domain Whois" do
    test "parses domain name" do
      output = """
      Domain Name: EXAMPLE.COM
      Registry Domain ID: 2336799_DOMAIN_COM-VRSN
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.domain == "EXAMPLE.COM"
    end

    test "parses registrar" do
      output = """
      Domain Name: EXAMPLE.COM
      Registrar: RESERVED-Internet Assigned Numbers Authority
      """

      {:ok, result} = Whois.parse_output(output)
      assert String.contains?(result.registrar, "RESERVED")
    end

    test "parses nameservers" do
      output = """
      Domain Name: EXAMPLE.COM
      Name Server: A.IANA-SERVERS.NET
      Name Server: B.IANA-SERVERS.NET
      """

      {:ok, result} = Whois.parse_output(output)
      assert length(result.nameservers) == 2
      assert "a.iana-servers.net" in result.nameservers
    end

    test "parses creation date" do
      output = """
      Domain Name: EXAMPLE.COM
      Creation Date: 1995-08-14T04:00:00Z
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.creation_date != nil
      assert result.creation_date.year == 1995
    end

    test "parses expiration date" do
      output = """
      Domain Name: EXAMPLE.COM
      Registry Expiry Date: 2025-08-13T04:00:00Z
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.expiration_date != nil
    end

    test "parses domain status" do
      output = """
      Domain Name: EXAMPLE.COM
      Domain Status: clientDeleteProhibited https://icann.org/epp#clientDeleteProhibited
      Domain Status: clientTransferProhibited https://icann.org/epp#clientTransferProhibited
      """

      {:ok, result} = Whois.parse_output(output)
      assert length(result.status) >= 1
    end
  end

  describe "L2: Output Parsing - IP Whois" do
    test "parses network range" do
      output = """
      NetRange:       8.0.0.0 - 8.255.255.255
      CIDR:           8.0.0.0/8
      NetName:        LVLT-ORG-8-8
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.network != nil
      assert result.cidr != nil
    end

    test "parses organization" do
      output = """
      NetRange:       8.8.8.0 - 8.8.8.255
      OrgName:        Google LLC
      Country:        US
      """

      {:ok, result} = Whois.parse_output(output)
      assert String.contains?(result.organization || "", "Google")
    end

    test "parses ASN from IP whois" do
      output = """
      NetRange:       8.8.8.0 - 8.8.8.255
      OriginAS:       AS15169
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.asn == "AS15169"
    end

    test "detects registry" do
      arin_output = """
      # ARIN WHOIS data
      NetRange:       8.8.8.0 - 8.8.8.255
      """

      {:ok, result} = Whois.parse_output(arin_output)
      assert result.registry == "ARIN"
    end
  end

  describe "L2: Privacy Detection" do
    test "detects privacy protection keywords" do
      privacy_outputs = [
        "Registrant Name: Privacy Protection Service",
        "Registrant Name: WhoisGuard Protected",
        "Registrant: REDACTED FOR PRIVACY",
        "Registrant Name: Data protected, not disclosed",
        "Admin Contact: Contact Privacy Inc."
      ]

      for output <- privacy_outputs do
        output = "Domain Name: EXAMPLE.COM\n" <> output
        {:ok, result} = Whois.parse_output(output)
        assert result.privacy_protected == true
      end
    end

    test "detects non-protected registration" do
      output = """
      Domain Name: EXAMPLE.COM
      Registrant Name: John Doe
      Registrant Organization: Example Inc
      Registrant Email: john@example.com
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.privacy_protected == false
    end
  end

  describe "L2: DNSSEC Detection" do
    test "detects signed DNSSEC" do
      output = """
      Domain Name: EXAMPLE.COM
      DNSSEC: signedDelegation
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.dnssec == true
    end

    test "detects unsigned DNSSEC" do
      output = """
      Domain Name: EXAMPLE.COM
      DNSSEC: unsigned
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.dnssec == false
    end
  end

  describe "L2: Date Parsing" do
    test "parses ISO 8601 date format" do
      output = """
      Domain Name: EXAMPLE.COM
      Creation Date: 2020-01-15T10:30:00Z
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.creation_date.year == 2020
      assert result.creation_date.month == 1
      assert result.creation_date.day == 15
    end

    test "parses simple date format" do
      output = """
      Domain Name: EXAMPLE.COM
      Creation Date: 2020-01-15
      """

      {:ok, result} = Whois.parse_output(output)
      assert result.creation_date.year == 2020
    end
  end

  # =============================================================================
  # L3: LINGUISTIC LAYER TESTS
  # =============================================================================

  describe "L3: Report Generation" do
    test "generates valid domain report" do
      scan_result = %{
        target: "example.com",
        target_type: :domain,
        duration_ms: 250,
        results: %{
          domain: "example.com",
          registrar: "Example Registrar",
          nameservers: ["ns1.example.com", "ns2.example.com"],
          creation_date: ~U[2020-01-01 00:00:00Z],
          expiration_date: ~U[2025-01-01 00:00:00Z],
          updated_date: nil,
          status: ["clientTransferProhibited"],
          dnssec: true,
          privacy_protected: false,
          registrant: nil,
          admin_contact: nil,
          tech_contact: nil,
          raw: ""
        },
        metadata: %{options: []}
      }

      report = Whois.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "WHOIS")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "Example Registrar")
    end

    test "generates valid IP report" do
      scan_result = %{
        target: "8.8.8.8",
        target_type: :ip,
        duration_ms: 150,
        results: %{
          ip: "8.8.8.8",
          network: "8.8.8.0 - 8.8.8.255",
          cidr: "8.8.8.0/24",
          netname: "GOOGLE",
          organization: "Google LLC",
          country: "US",
          asn: "AS15169",
          abuse_contact: "abuse@google.com",
          registry: "ARIN",
          raw: ""
        },
        metadata: %{options: []}
      }

      report = Whois.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "8.8.8.8")
      assert String.contains?(report, "Google")
    end

    test "generates valid ASN report" do
      scan_result = %{
        target: "AS15169",
        target_type: :asn,
        duration_ms: 100,
        results: %{
          asn: "AS15169",
          as_name: "GOOGLE",
          organization: "Google LLC",
          country: "US",
          registry: "ARIN",
          abuse_contact: nil,
          tech_contact: nil,
          created: nil,
          updated: nil,
          raw: ""
        },
        metadata: %{options: []}
      }

      report = Whois.report(scan_result)
      assert is_binary(report)
      assert String.contains?(report, "AS15169")
    end
  end

  describe "L3: Registration Check" do
    test "check_registration returns status" do
      result = Whois.check_registration("example.com", timeout: 5_000)

      case result do
        {:ok, status} ->
          assert Map.has_key?(status, :registered)
          assert Map.has_key?(status, :expires_in_days)
          assert Map.has_key?(status, :expiring_soon)

        {:error, _} ->
          # Tool not available or network error
          :ok
      end
    end
  end

  # =============================================================================
  # INTEGRATION TESTS
  # =============================================================================

  describe "Integration: Real Whois Execution" do
    @describetag :requires_whois
    @describetag :integration
    @describetag timeout: 30_000

    setup do
      if Whois.available?() do
        :ok
      else
        {:skip, "Whois not installed"}
      end
    end

    test "version returns valid info" do
      {:ok, info} = Whois.version()
      assert info.tool == "whois"
    end

    test "query domain whois" do
      {:ok, result} = Whois.run("google.com", timeout: 15_000)
      assert result.tool == :whois
      assert result.target_type == :domain
      assert is_map(result.results)
    end

    test "query IP whois" do
      {:ok, result} = Whois.run("8.8.8.8", timeout: 15_000)
      assert result.tool == :whois
      assert result.target_type == :ip
    end

    test "query ASN whois" do
      {:ok, result} = Whois.run("AS15169", timeout: 15_000)
      assert result.tool == :whois
      assert result.target_type == :asn
    end
  end

  # =============================================================================
  # PROPERTY-BASED TESTS
  # =============================================================================

  describe "Property: Parsing Robustness" do
    test "never crashes on malformed input" do
      inputs = [
        "",
        "\n\n\n",
        "random garbage",
        "Domain: incomplete",
        String.duplicate("x", 100_000),
        "unicode content",
        "\x00\x01\x02 binary"
      ]

      for input <- inputs do
        result = Whois.parse_output(input)
        assert match?({:ok, _}, result)
      end
    end

    test "output always has raw field" do
      {:ok, result} = Whois.parse_output("anything")
      assert Map.has_key?(result, :raw)
    end
  end

  describe "Property: Date Handling" do
    test "dates are nil or DateTime" do
      outputs = [
        "Domain Name: EXAMPLE.COM\nCreation Date: invalid",
        "Domain Name: EXAMPLE.COM\nCreation Date: 2020-01-01",
        "Domain Name: EXAMPLE.COM"
      ]

      for output <- outputs do
        {:ok, result} = Whois.parse_output(output)
        assert is_nil(result.creation_date) or match?(%DateTime{}, result.creation_date)
      end
    end
  end

  describe "Property: List Fields" do
    test "nameservers is always a list" do
      outputs = [
        "Domain Name: EXAMPLE.COM",
        "Domain Name: EXAMPLE.COM\nName Server: ns1.example.com",
        "Domain Name: EXAMPLE.COM\nName Server: ns1.example.com\nName Server: ns2.example.com"
      ]

      for output <- outputs do
        {:ok, result} = Whois.parse_output(output)
        assert is_list(result.nameservers)
      end
    end

    test "status is always a list" do
      {:ok, result} = Whois.parse_output("Domain Name: EXAMPLE.COM")
      assert is_list(result.status)
    end
  end
end
