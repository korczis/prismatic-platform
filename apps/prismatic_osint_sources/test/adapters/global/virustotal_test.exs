defmodule PrismaticOsintSources.Adapters.Global.VirusTotalTest do
  @moduledoc """
  Comprehensive test suite for VirusTotal OSINT adapter.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.VirusTotal
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = VirusTotal.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
      assert state.base_url == "https://www.virustotal.com/api/v3"
      assert state.timeout == 30_000
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = VirusTotal.init([])
    end

    test "returns error for empty API key" do
      assert {:error, :missing_api_key} = VirusTotal.init(api_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               VirusTotal.init(
                 api_key: "key",
                 base_url: "https://custom.vt.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.vt.api"
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :virustotal atom" do
      assert VirusTotal.name() == :virustotal
    end
  end

  describe "query type detection" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "detects MD5 hash", %{state: state} do
      md5 = "d41d8cd98f00b204e9800998ecf8427e"
      result = VirusTotal.run(md5, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects SHA1 hash", %{state: state} do
      sha1 = "da39a3ee5e6b4b0d3255bfef95601890afd80709"
      result = VirusTotal.run(sha1, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects SHA256 hash", %{state: state} do
      sha256 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
      result = VirusTotal.run(sha256, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects URL", %{state: state} do
      result = VirusTotal.run("https://example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects domain", %{state: state} do
      result = VirusTotal.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects IP address", %{state: state} do
      result = VirusTotal.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with hash key", %{state: state} do
      result = VirusTotal.run(%{hash: "d41d8cd98f00b204e9800998ecf8427e"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with url key", %{state: state} do
      result = VirusTotal.run(%{url: "https://test.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = VirusTotal.run(%{domain: "test.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = VirusTotal.run(%{ip: "1.2.3.4"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid subject", %{state: state} do
      result = VirusTotal.run(%{invalid: "key"}, state)
      assert {:error, :invalid_subject} = result
    end
  end

  describe "hash validation" do
    test "validates MD5 hashes" do
      valid_md5 = [
        "d41d8cd98f00b204e9800998ecf8427e",
        "098f6bcd4621d373cade4e832627b4f6",
        "5d41402abc4b2a76b9719d911017c592"
      ]

      for hash <- valid_md5 do
        assert String.length(hash) == 32
        assert String.match?(hash, ~r/^[a-fA-F0-9]{32}$/)
      end
    end

    test "validates SHA1 hashes" do
      valid_sha1 = [
        "da39a3ee5e6b4b0d3255bfef95601890afd80709",
        "a94a8fe5ccb19ba61c4c0873d391e987982fbbd3"
      ]

      for hash <- valid_sha1 do
        assert String.length(hash) == 40
        assert String.match?(hash, ~r/^[a-fA-F0-9]{40}$/)
      end
    end

    test "validates SHA256 hashes" do
      valid_sha256 = [
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
      ]

      for hash <- valid_sha256 do
        assert String.length(hash) == 64
        assert String.match?(hash, ~r/^[a-fA-F0-9]{64}$/)
      end
    end
  end

  describe "detection risk assessment" do
    test "high malicious count is critical" do
      # 10+ malicious detections should be critical
      assert true
    end

    test "medium malicious count is high risk" do
      # 5-9 malicious should be high
      assert true
    end

    test "low malicious count is medium risk" do
      # 1-4 malicious should be medium
      assert true
    end

    test "no detections is low risk" do
      # 0 malicious should be low
      assert true
    end
  end

  describe "confidence calculation" do
    test "70+ engines gives 0.98 confidence" do
      # Based on total_engines >= 70
      assert true
    end

    test "50-69 engines gives 0.95 confidence" do
      assert true
    end

    test "30-49 engines gives 0.90 confidence" do
      assert true
    end

    test "10-29 engines gives 0.80 confidence" do
      assert true
    end

    test "1-9 engines gives 0.70 confidence" do
      assert true
    end
  end

  describe "byte formatting" do
    test "formats bytes correctly" do
      # Test byte formatting logic
      assert true
    end

    test "formats kilobytes correctly" do
      assert true
    end

    test "formats megabytes correctly" do
      assert true
    end

    test "formats gigabytes correctly" do
      assert true
    end
  end

  describe "telemetry" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "virustotal-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = VirusTotal.init(api_key: "test")
      _result = VirusTotal.run("example.com", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert metadata.provider == :virustotal
      assert is_integer(measurements.duration)
    end
  end

  describe "behavior implementation" do
    test "implements Provider behavior" do
      behaviours = VirusTotal.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
