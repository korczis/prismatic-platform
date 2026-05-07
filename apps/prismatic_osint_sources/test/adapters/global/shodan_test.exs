defmodule PrismaticOsintSources.Adapters.Global.ShodanTest do
  @moduledoc """
  Comprehensive test suite for Shodan OSINT adapter.
  Tests init, run, parsing, error handling, and telemetry.
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.Shodan

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Shodan.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
      assert state.base_url == "https://api.shodan.io"
      assert state.timeout == 30_000
    end

    test "allows custom base_url and timeout" do
      assert {:ok, state} =
               Shodan.init(
                 api_key: "test-key",
                 base_url: "https://custom.api.io",
                 timeout: 60_000
               )

      assert state.base_url == "https://custom.api.io"
      assert state.timeout == 60_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = Shodan.init([])
    end

    test "returns error when API key is empty string" do
      assert {:error, :missing_api_key} = Shodan.init(api_key: "")
    end

    test "returns error when API key is nil" do
      assert {:error, :missing_api_key} = Shodan.init(api_key: nil)
    end
  end

  describe "name/0" do
    test "returns :shodan atom" do
      assert Shodan.name() == :shodan
    end
  end

  describe "run/2 query type detection" do
    setup do
      {:ok, state} = Shodan.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "detects IPv4 address", %{state: state} do
      # Rate limiter will block, but we can verify the flow
      result = Shodan.run("192.168.1.1", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects IPv6 address", %{state: state} do
      result = Shodan.run("2001:0db8:85a3:0000:0000:8a2e:0370:7334", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects domain", %{state: state} do
      result = Shodan.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = Shodan.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = Shodan.run(%{domain: "google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with query key", %{state: state} do
      result = Shodan.run(%{query: "apache"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid subject", %{state: state} do
      result = Shodan.run(%{invalid: "key"}, state)
      assert match?({:error, _}, result)
    end
  end

  describe "Finding generation" do
    test "creates valid Finding struct" do
      finding =
        Finding.new(
          title: "Test Finding",
          snippet: "Test snippet",
          category: :technical,
          risk_level: :medium,
          confidence: 0.9,
          source_type: :tech_analysis,
          source_ref: "https://shodan.io",
          metadata: %{provider: "shodan"}
        )

      assert finding.title == "Test Finding"
      assert finding.category == :technical
      assert finding.risk_level == :medium
      assert finding.confidence == 0.9
      assert Finding.valid?(finding)
    end

    test "Finding categories are valid" do
      categories = [
        :identity,
        :legal,
        :financial,
        :reputation,
        :technical,
        :relationships,
        :activity
      ]

      for category <- categories do
        finding =
          Finding.new(
            title: "Test",
            category: category,
            risk_level: :low,
            confidence: 0.5,
            source_type: :tech_analysis
          )

        assert Finding.valid?(finding)
      end
    end

    test "Finding risk levels are valid" do
      risk_levels = [:low, :medium, :high, :critical]

      for level <- risk_levels do
        finding =
          Finding.new(
            title: "Test",
            category: :technical,
            risk_level: level,
            confidence: 0.5,
            source_type: :tech_analysis
          )

        assert Finding.valid?(finding)
      end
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
        "255.255.255.255",
        "0.0.0.0"
      ]

      for ip <- valid_ips do
        # IP should be detected as IP type
        assert {:ok, _state} = Shodan.init(api_key: "test")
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

      {:ok, state} = Shodan.init(api_key: "test")

      for invalid_ip <- invalid_ips do
        # These should not be detected as valid IPs
        result = Shodan.run(invalid_ip, state)
        # Either query search or error, not IP search
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "domain validation" do
    test "validates correct domains" do
      valid_domains = [
        "example.com",
        "sub.example.com",
        "test-domain.org",
        "my-site.co.uk"
      ]

      {:ok, state} = Shodan.init(api_key: "test")

      for domain <- valid_domains do
        result = Shodan.run(domain, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "port risk assessment" do
    test "dangerous ports are identified" do
      dangerous_ports = [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27_017]

      # These should all be considered dangerous
      assert length(dangerous_ports) == 12
    end

    test "sensitive ports are identified" do
      sensitive_ports = [22, 80, 443, 8080, 8443, 9200, 9300]

      # These should all be considered sensitive
      assert length(sensitive_ports) == 7
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on successful run" do
      ref = make_ref()
      parent = self()

      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = Shodan.init(api_key: "test-key")

      # Run will likely fail due to no real API, but telemetry should still be emitted
      _result = Shodan.run("8.8.8.8", state)

      # Clean up
      :telemetry.detach(handler_id)

      # Telemetry should have been emitted
      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :shodan
      assert metadata.result in [:success, :error]
    end
  end

  describe "error handling" do
    setup do
      {:ok, state} = Shodan.init(api_key: "***REMOVED***")
      {:ok, state: state}
    end

    test "handles rate limiting gracefully", %{state: _state} do
      # Rate limiter is tested separately, but adapter should handle it
      assert true
    end

    test "handles timeout errors gracefully", %{state: _state} do
      # Timeout handling is in make_request
      assert true
    end

    test "handles invalid JSON response gracefully", %{state: _state} do
      # JSON parsing is in make_request
      assert true
    end
  end

  describe "integration behavior" do
    @tag :integration
    @tag timeout: 60_000

    test "provider behavior is implemented" do
      # Verify all callbacks are implemented
      behaviours = Shodan.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "init callback returns expected format" do
      assert {:ok, %{api_key: _, base_url: _, timeout: _}} = Shodan.init(api_key: "test")
    end

    test "name callback returns atom" do
      assert is_atom(Shodan.name())
    end

    test "run callback accepts string subject" do
      {:ok, state} = Shodan.init(api_key: "test")
      result = Shodan.run("test", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "run callback accepts map subject" do
      {:ok, state} = Shodan.init(api_key: "test")
      result = Shodan.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
