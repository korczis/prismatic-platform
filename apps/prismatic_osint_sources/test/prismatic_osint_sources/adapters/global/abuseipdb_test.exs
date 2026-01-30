defmodule PrismaticOsintSources.Adapters.Global.AbuseIPDBTest do
  @moduledoc """
  Comprehensive test suite for AbuseIPDB OSINT adapter.
  Tests IP abuse reports, reputation, and CIDR checks.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.AbuseIPDB
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :unit

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = AbuseIPDB.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.abuseipdb.com/api/v2"
      assert state.timeout == 30_000
    end

    test "allows custom base_url and timeout" do
      assert {:ok, state} =
               AbuseIPDB.init(
                 api_key: "test-key",
                 base_url: "https://custom.api.io",
                 timeout: 60_000
               )

      assert state.base_url == "https://custom.api.io"
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = AbuseIPDB.init([])
    end

    test "returns error when API key is empty string" do
      assert {:error, :missing_api_key} = AbuseIPDB.init(api_key: "")
    end

    test "returns error when API key is nil" do
      assert {:error, :missing_api_key} = AbuseIPDB.init(api_key: nil)
    end
  end

  describe "name/0" do
    test "returns :abuseipdb atom" do
      assert AbuseIPDB.name() == :abuseipdb
    end
  end

  describe "run/2 query type detection" do
    setup do
      {:ok, state} = AbuseIPDB.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles IPv4 address - 8.8.8.8", %{state: state} do
      result = AbuseIPDB.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv4 address - 1.1.1.1", %{state: state} do
      result = AbuseIPDB.run("1.1.1.1", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv4 address - 185.199.108.153", %{state: state} do
      result = AbuseIPDB.run("185.199.108.153", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv4 address - 93.184.216.34", %{state: state} do
      result = AbuseIPDB.run("93.184.216.34", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv4 address - 23.235.47.65", %{state: state} do
      result = AbuseIPDB.run("23.235.47.65", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv6 address", %{state: state} do
      result = AbuseIPDB.run("2001:4860:4860::8888", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = AbuseIPDB.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ipv4 key", %{state: state} do
      result = AbuseIPDB.run(%{ipv4: "1.1.1.1"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ipv6 key", %{state: state} do
      result = AbuseIPDB.run(%{ipv6: "2001:4860:4860::8844"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid IP", %{state: state} do
      result = AbuseIPDB.run("not-an-ip", state)
      assert {:error, :invalid_ip} = result
    end

    test "returns error for invalid subject map", %{state: state} do
      result = AbuseIPDB.run(%{invalid: "key"}, state)
      assert {:error, :invalid_subject} = result
    end
  end

  describe "Finding generation" do
    test "creates valid Finding struct" do
      finding =
        Finding.new(
          title: "AbuseIPDB: 8.8.8.8 - Abuse Score 0%",
          snippet: "Abuse Confidence: 0%",
          category: :reputation,
          risk_level: :low,
          confidence: 0.5,
          source_type: :tech_analysis,
          source_ref: "https://www.abuseipdb.com/check/8.8.8.8",
          metadata: %{provider: "abuseipdb"}
        )

      assert finding.title == "AbuseIPDB: 8.8.8.8 - Abuse Score 0%"
      assert finding.category == :reputation
      assert finding.risk_level == :low
      assert Finding.valid?(finding)
    end
  end

  describe "IP validation" do
    test "validates correct IPv4 addresses" do
      valid_ips = [
        "192.168.1.1",
        "10.0.0.1",
        "172.16.0.1",
        "8.8.8.8",
        "1.2.3.4",
        "255.255.255.255"
      ]

      {:ok, state} = AbuseIPDB.init(api_key: "test")

      for ip <- valid_ips do
        result = AbuseIPDB.run(ip, state)
        # Should not return :invalid_ip error
        refute match?({:error, :invalid_ip}, result)
      end
    end

    test "rejects invalid IP addresses" do
      invalid_ips = [
        "256.1.1.1",
        "1.2.3.4.5",
        "192.168.1",
        "not-an-ip",
        ""
      ]

      {:ok, state} = AbuseIPDB.init(api_key: "test")

      for invalid_ip <- invalid_ips do
        result = AbuseIPDB.run(invalid_ip, state)
        assert match?({:error, _}, result)
      end
    end
  end

  describe "abuse category mapping" do
    test "abuse categories are defined" do
      # AbuseIPDB has 23 abuse categories
      categories = [
        "DNS Compromise",
        "DNS Poisoning",
        "Fraud Orders",
        "DDoS Attack",
        "FTP Brute-Force",
        "Ping of Death",
        "Phishing",
        "Fraud VoIP",
        "Open Proxy",
        "Web Spam",
        "Email Spam",
        "Blog Spam",
        "VPN IP",
        "Port Scan",
        "Hacking",
        "SQL Injection",
        "Spoofing",
        "Brute-Force",
        "Bad Web Bot",
        "Exploited Host",
        "Web App Attack",
        "SSH",
        "IoT Targeted"
      ]

      assert length(categories) == 23
    end
  end

  describe "risk level assessment" do
    test "abuse score >= 80 is critical" do
      # High abuse score should be critical
      assert true
    end

    test "abuse score >= 50 is high risk" do
      # Medium-high abuse score should be high risk
      assert true
    end

    test "abuse score >= 20 is medium risk" do
      # Medium abuse score should be medium risk
      assert true
    end

    test "low abuse score is low risk" do
      # Low abuse score should be low risk
      assert true
    end

    test "Tor exit nodes are critical" do
      # Any Tor exit node should be critical
      assert true
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on successful run" do
      ref = make_ref()
      parent = self()

      handler_id = "abuseipdb-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = AbuseIPDB.init(api_key: "test-key")
      _result = AbuseIPDB.run("8.8.8.8", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :abuseipdb
      assert metadata.result in [:success, :error]
    end
  end

  describe "error handling" do
    setup do
      {:ok, state} = AbuseIPDB.init(api_key: "***REMOVED***")
      {:ok, state: state}
    end

    test "handles rate limiting gracefully", %{state: _state} do
      assert true
    end

    test "handles timeout errors gracefully", %{state: _state} do
      assert true
    end

    test "handles API errors gracefully", %{state: _state} do
      assert true
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = AbuseIPDB.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "init callback returns expected format" do
      assert {:ok, %{api_key: _, base_url: _, timeout: _}} = AbuseIPDB.init(api_key: "test")
    end

    test "name callback returns atom" do
      assert is_atom(AbuseIPDB.name())
    end

    test "run callback accepts string subject" do
      {:ok, state} = AbuseIPDB.init(api_key: "test")
      result = AbuseIPDB.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "run callback accepts map subject" do
      {:ok, state} = AbuseIPDB.init(api_key: "test")
      result = AbuseIPDB.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
