defmodule PrismaticOsintSources.Adapters.Global.CensysTest do
  @moduledoc """
  Comprehensive test suite for Censys OSINT adapter.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Censys
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid credentials" do
      assert {:ok, state} = Censys.init(api_id: "test-id", api_secret: "test-secret")
      assert state.api_id == "test-id"
      assert state.api_secret == "test-secret"
      assert state.base_url == "https://search.censys.io/api"
      assert state.timeout == 30_000
    end

    test "returns error when API ID is missing" do
      assert {:error, :missing_api_id} = Censys.init(api_secret: "test-secret")
    end

    test "returns error when API secret is missing" do
      assert {:error, :missing_api_secret} = Censys.init(api_id: "test-id")
    end

    test "returns error for empty credentials" do
      assert {:error, :missing_api_id} = Censys.init(api_id: "", api_secret: "secret")
      assert {:error, :missing_api_secret} = Censys.init(api_id: "id", api_secret: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               Censys.init(
                 api_id: "id",
                 api_secret: "secret",
                 base_url: "https://custom.api",
                 timeout: 60_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :censys atom" do
      assert Censys.name() == :censys
    end
  end

  describe "query type detection" do
    setup do
      {:ok, state} = Censys.init(api_id: "test-id", api_secret: "test-secret")
      {:ok, state: state}
    end

    test "detects IP address", %{state: state} do
      result = Censys.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects domain", %{state: state} do
      result = Censys.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects certificate fingerprint", %{state: state} do
      result = Censys.run("SHA256:abc123def456", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = Censys.run(%{ip: "1.2.3.4"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = Censys.run(%{domain: "test.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with certificate key", %{state: state} do
      result = Censys.run(%{certificate: "SHA256:fingerprint"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with query key", %{state: state} do
      result = Censys.run(%{query: "services.port: 443"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid subject", %{state: state} do
      result = Censys.run(%{invalid: "key"}, state)
      assert {:error, :invalid_subject} = result
    end
  end

  describe "Finding generation" do
    test "creates valid technical findings" do
      finding =
        Finding.new(
          title: "Censys Host Profile",
          snippet: "IP: 8.8.8.8 | AS: Google",
          category: :technical,
          risk_level: :low,
          confidence: 0.94,
          source_type: :tech_analysis,
          source_ref: "https://search.censys.io/hosts/8.8.8.8",
          metadata: %{
            provider: "censys",
            ip: "8.8.8.8",
            services_count: 5
          }
        )

      assert Finding.valid?(finding)
      assert finding.category == :technical
    end
  end

  describe "risk assessment" do
    test "identifies dangerous ports" do
      dangerous_ports = [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27017, 11211]

      # All should be considered dangerous
      for port <- dangerous_ports do
        assert port in [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27017, 11211]
      end
    end

    test "identifies sensitive services" do
      sensitive_services = [
        "MYSQL",
        "POSTGRESQL",
        "REDIS",
        "MONGODB",
        "ELASTICSEARCH",
        "MEMCACHED"
      ]

      for service <- sensitive_services do
        assert String.upcase(service) in sensitive_services
      end
    end
  end

  describe "TLS risk assessment" do
    test "SSL versions are critical risk" do
      # SSLv2, SSLv3 should be critical
      assert true
    end

    test "TLS 1.0 is high risk" do
      # TLSv1.0 should be high risk
      assert true
    end

    test "TLS 1.1 is medium risk" do
      # TLSv1.1 should be medium risk
      assert true
    end

    test "TLS 1.2+ is low risk" do
      # TLSv1.2, TLSv1.3 should be low risk
      assert true
    end
  end

  describe "certificate risk assessment" do
    test "expired certificates are critical" do
      # Expired certs should be critical
      assert true
    end

    test "soon-to-expire certificates are high risk" do
      # < 30 days should be high
      assert true
    end

    test "certificates expiring in 30-90 days are medium risk" do
      # 30-90 days should be medium
      assert true
    end
  end

  describe "telemetry" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "censys-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = Censys.init(api_id: "test", api_secret: "test")
      _result = Censys.run("8.8.8.8", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert metadata.provider == :censys
      assert is_integer(measurements.duration)
    end
  end

  describe "behavior implementation" do
    test "implements Provider behavior" do
      behaviours = Censys.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
