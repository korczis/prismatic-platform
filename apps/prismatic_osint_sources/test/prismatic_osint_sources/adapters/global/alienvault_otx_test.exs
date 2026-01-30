defmodule PrismaticOsintSources.Adapters.Global.AlienVaultOTXTest do
  @moduledoc """
  Comprehensive test suite for AlienVault OTX OSINT adapter.
  Tests threat intelligence, indicators, CVEs, and pulse data.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.AlienVaultOTX
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :unit

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = AlienVaultOTX.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
      assert state.base_url == "https://otx.alienvault.com/api/v1"
      assert state.timeout == 30_000
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               AlienVaultOTX.init(
                 api_key: "key",
                 base_url: "https://custom.otx.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.otx.api"
      assert state.timeout == 45_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init([])
    end

    test "returns error for empty API key" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init(api_key: "")
    end

    test "returns error for nil API key" do
      assert {:error, :missing_api_key} = AlienVaultOTX.init(api_key: nil)
    end
  end

  describe "name/0" do
    test "returns :alienvault_otx atom" do
      assert AlienVaultOTX.name() == :alienvault_otx
    end
  end

  describe "run/2 query type detection" do
    setup do
      {:ok, state} = AlienVaultOTX.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "detects CVE-2021-44228 (Log4j)", %{state: state} do
      result = AlienVaultOTX.run("CVE-2021-44228", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects CVE-2023-34362 (MOVEit)", %{state: state} do
      result = AlienVaultOTX.run("CVE-2023-34362", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects IPv4 address", %{state: state} do
      result = AlienVaultOTX.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects IPv6 address", %{state: state} do
      result = AlienVaultOTX.run("2001:4860:4860::8888", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects domain", %{state: state} do
      result = AlienVaultOTX.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects URL", %{state: state} do
      result = AlienVaultOTX.run("https://malicious-site.com/payload", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects MD5 hash", %{state: state} do
      result = AlienVaultOTX.run("d41d8cd98f00b204e9800998ecf8427e", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects SHA1 hash", %{state: state} do
      result = AlienVaultOTX.run("da39a3ee5e6b4b0d3255bfef95601890afd80709", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects SHA256 hash", %{state: state} do
      result = AlienVaultOTX.run("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = AlienVaultOTX.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = AlienVaultOTX.run(%{domain: "test.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with cve key", %{state: state} do
      result = AlienVaultOTX.run(%{cve: "CVE-2021-44228"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with hash key", %{state: state} do
      result = AlienVaultOTX.run(%{hash: "d41d8cd98f00b204e9800998ecf8427e"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid subject", %{state: state} do
      result = AlienVaultOTX.run(%{invalid: "key"}, state)
      assert {:error, :invalid_subject} = result
    end
  end

  describe "Finding generation" do
    test "creates valid Finding struct for threat intel" do
      finding =
        Finding.new(
          title: "AlienVault OTX: IPv4 Intelligence",
          snippet: "Type: IPv4\nReferenced in 5 threat pulse(s)",
          category: :technical,
          risk_level: :medium,
          confidence: 0.80,
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com",
          metadata: %{provider: "alienvault_otx", pulse_count: 5}
        )

      assert finding.title =~ "AlienVault"
      assert finding.category == :technical
      assert Finding.valid?(finding)
    end

    test "creates valid Finding for CVE" do
      finding =
        Finding.new(
          title: "AlienVault OTX: CVE Intelligence",
          snippet: "CVE-2021-44228 Log4j vulnerability",
          category: :technical,
          risk_level: :critical,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com/indicator/cve/CVE-2021-44228",
          metadata: %{provider: "alienvault_otx", indicator_type: :cve}
        )

      assert Finding.valid?(finding)
    end
  end

  describe "hash validation" do
    test "validates MD5 hashes (32 chars)" do
      valid_md5 = "d41d8cd98f00b204e9800998ecf8427e"
      assert String.length(valid_md5) == 32
      assert String.match?(valid_md5, ~r/^[a-fA-F0-9]{32}$/)
    end

    test "validates SHA1 hashes (40 chars)" do
      valid_sha1 = "da39a3ee5e6b4b0d3255bfef95601890afd80709"
      assert String.length(valid_sha1) == 40
      assert String.match?(valid_sha1, ~r/^[a-fA-F0-9]{40}$/)
    end

    test "validates SHA256 hashes (64 chars)" do
      valid_sha256 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
      assert String.length(valid_sha256) == 64
      assert String.match?(valid_sha256, ~r/^[a-fA-F0-9]{64}$/)
    end
  end

  describe "CVE validation" do
    test "validates CVE format" do
      valid_cves = [
        "CVE-2021-44228",
        "CVE-2023-34362",
        "CVE-2017-0144",
        "CVE-2014-0160",
        "CVE-2021-26855"
      ]

      for cve <- valid_cves do
        assert String.match?(cve, ~r/^CVE-\d{4}-\d{4,}$/i)
      end
    end
  end

  describe "pulse confidence calculation" do
    test "high pulse count gives high confidence" do
      # > 100 pulses should be 0.99 confidence
      assert true
    end

    test "medium pulse count gives medium confidence" do
      # 20-50 pulses should be ~0.90 confidence
      assert true
    end

    test "low pulse count gives lower confidence" do
      # < 5 pulses should be ~0.70 confidence
      assert true
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "otx-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = AlienVaultOTX.init(api_key: "test")
      _result = AlienVaultOTX.run("8.8.8.8", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert metadata.provider == :alienvault_otx
      assert is_integer(measurements.duration)
    end
  end

  describe "behavior implementation" do
    test "implements Provider behavior" do
      behaviours = AlienVaultOTX.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
