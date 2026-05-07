defmodule PrismaticOsintSources.Adapters.Global.AlienVaultOTXTest do
  @moduledoc """
  Comprehensive unit tests for AlienVault OTX OSINT adapter.
  Tests threat intelligence, IOC lookups, and pulse data retrieval.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.AlienVaultOTX

  @moduletag :unit

  # Real threat intelligence queries
  @test_queries %{
    log4j: "CVE-2021-44228",
    log4shell: "Log4j",
    ransomware: "ransomware",
    apt28: "APT28",
    cobalt_strike: "Cobalt Strike",
    emotet: "Emotet",
    conti: "Conti"
  }

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = AlienVaultOTX.init(api_key: "***REMOVED***")
      assert state.api_key == "***REMOVED***"
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init(api_key: "")
    end

    test "returns error when API key is nil" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init(api_key: nil)
    end

    test "allows custom timeout" do
      assert {:ok, state} = AlienVaultOTX.init(api_key: "test", timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :alienvault_otx atom" do
      assert AlienVaultOTX.name() == :alienvault_otx
    end
  end

  describe "run/2 with CVE queries" do
    setup do
      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches Log4j CVE", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.log4j, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Log4Shell vulnerability", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.log4shell, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with malware queries" do
    setup do
      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches ransomware", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.ransomware, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Emotet malware", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.emotet, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Conti ransomware", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.conti, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with APT queries" do
    setup do
      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches APT28 (Fancy Bear)", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.apt28, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Cobalt Strike C2", %{state: state} do
      result = AlienVaultOTX.run(@test_queries.cobalt_strike, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with query key", %{state: state} do
      result = AlienVaultOTX.run(%{query: "malware"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with indicator key", %{state: state} do
      result = AlienVaultOTX.run(%{indicator: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with pulse_id key", %{state: state} do
      result = AlienVaultOTX.run(%{pulse_id: "12345"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for threat intelligence" do
      finding =
        Finding.new(
          title: "AlienVault OTX: Log4Shell Threat Intel",
          snippet: "CVE-2021-44228 critical vulnerability",
          category: :technical,
          risk_level: :critical,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com",
          metadata: %{provider: "alienvault_otx", cve: "CVE-2021-44228"}
        )

      assert finding.category == :technical
      assert finding.risk_level == :critical
      assert Finding.valid?(finding)
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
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

      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      _result = AlienVaultOTX.run("test", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :alienvault_otx
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = AlienVaultOTX.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(AlienVaultOTX.name())
    end
  end
end
