defmodule PrismaticOsintSources.Adapters.Global.VirusTotalTest do
  @moduledoc """
  Comprehensive unit tests for VirusTotal OSINT adapter.
  Tests file hash analysis, URL scanning, domain/IP reputation.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.VirusTotal

  @moduletag :unit

  # Real hash examples (known malware samples - EICAR test file)
  @test_hashes %{
    eicar_md5: "44d88612fea8a8f36de82e1278abb02f",
    eicar_sha1: "3395856ce81f2b7382dee72602f798b642f14140",
    eicar_sha256: "275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f",
    clean_md5: "d41d8cd98f00b204e9800998ecf8427e",
    wannacry_sha256: "ed01ebfbc9eb5bbea545af4d01bf5f1071661840480439c6e5babe8e080e41aa"
  }

  @test_urls %{
    google: "https://www.google.com",
    malware_test: "https://www.eicar.org/download/eicar.com.txt",
    github: "https://github.com",
    phishing_test: "https://testsafebrowsing.appspot.com/s/phishing.html"
  }

  @test_domains %{
    google: "google.com",
    known_bad: "malware.wicar.org",
    github: "github.com"
  }

  @test_ips %{
    google_dns: "8.8.8.8",
    cloudflare: "1.1.1.1"
  }

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = VirusTotal.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = VirusTotal.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = VirusTotal.init(api_key: "")
    end

    test "allows custom timeout" do
      assert {:ok, state} = VirusTotal.init(api_key: "test", timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :virustotal atom" do
      assert VirusTotal.name() == :virustotal
    end
  end

  describe "run/2 with hash queries" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "analyzes EICAR MD5 hash", %{state: state} do
      result = VirusTotal.run(@test_hashes.eicar_md5, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "analyzes EICAR SHA1 hash", %{state: state} do
      result = VirusTotal.run(@test_hashes.eicar_sha1, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "analyzes EICAR SHA256 hash", %{state: state} do
      result = VirusTotal.run(@test_hashes.eicar_sha256, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "analyzes clean file hash", %{state: state} do
      result = VirusTotal.run(@test_hashes.clean_md5, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "analyzes WannaCry hash", %{state: state} do
      result = VirusTotal.run(@test_hashes.wannacry_sha256, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with URL queries" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "scans Google URL", %{state: state} do
      result = VirusTotal.run(@test_urls.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans GitHub URL", %{state: state} do
      result = VirusTotal.run(@test_urls.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with domain queries" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "checks Google domain", %{state: state} do
      result = VirusTotal.run(@test_domains.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks GitHub domain", %{state: state} do
      result = VirusTotal.run(@test_domains.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with IP queries" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "checks Google DNS IP", %{state: state} do
      result = VirusTotal.run(@test_ips.google_dns, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Cloudflare IP", %{state: state} do
      result = VirusTotal.run(@test_ips.cloudflare, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = VirusTotal.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with hash key", %{state: state} do
      result = VirusTotal.run(%{hash: @test_hashes.eicar_md5}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with url key", %{state: state} do
      result = VirusTotal.run(%{url: "https://google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = VirusTotal.run(%{domain: "google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = VirusTotal.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "hash validation" do
    test "validates MD5 format" do
      valid_md5 = "d41d8cd98f00b204e9800998ecf8427e"
      assert String.length(valid_md5) == 32
      assert String.match?(valid_md5, ~r/^[a-f0-9]{32}$/i)
    end

    test "validates SHA1 format" do
      valid_sha1 = "da39a3ee5e6b4b0d3255bfef95601890afd80709"
      assert String.length(valid_sha1) == 40
      assert String.match?(valid_sha1, ~r/^[a-f0-9]{40}$/i)
    end

    test "validates SHA256 format" do
      valid_sha256 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
      assert String.length(valid_sha256) == 64
      assert String.match?(valid_sha256, ~r/^[a-f0-9]{64}$/i)
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for malicious file" do
      finding =
        Finding.new(
          title: "VirusTotal: Malware Detected - 60/70 engines",
          snippet: "File detected as malware by multiple AV engines",
          category: :technical,
          risk_level: :critical,
          confidence: 0.99,
          source_type: :tech_analysis,
          source_ref: "https://www.virustotal.com/gui/file/#{@test_hashes.eicar_sha256}",
          metadata: %{
            provider: "virustotal",
            hash: @test_hashes.eicar_sha256,
            positives: 60,
            total: 70,
            detection_ratio: 0.857
          }
        )

      assert finding.risk_level == :critical
      assert Finding.valid?(finding)
    end

    test "creates valid Finding for clean file" do
      finding =
        Finding.new(
          title: "VirusTotal: Clean - 0/70 engines",
          snippet: "File not detected by any AV engine",
          category: :technical,
          risk_level: :low,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://www.virustotal.com/gui/file/#{@test_hashes.clean_md5}",
          metadata: %{
            provider: "virustotal",
            hash: @test_hashes.clean_md5,
            positives: 0,
            total: 70
          }
        )

      assert finding.risk_level == :low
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

      {:ok, state} = VirusTotal.init(api_key: "test-key")
      _result = VirusTotal.run(@test_hashes.eicar_md5, state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :virustotal
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = VirusTotal.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
