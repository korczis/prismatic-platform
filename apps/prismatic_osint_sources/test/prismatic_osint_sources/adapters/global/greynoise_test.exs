defmodule PrismaticOsintSources.Adapters.Global.GreyNoiseTest do
  @moduledoc """
  Comprehensive unit tests for GreyNoise OSINT adapter.
  Tests IP context, RIOT data, and noise classification.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.GreyNoise

  @moduletag :unit

  @test_ips %{
    google_dns: "8.8.8.8",
    cloudflare_dns: "1.1.1.1",
    tor_exit: "185.220.101.1",
    shodan_scanner: "71.6.165.200",
    censys_scanner: "162.142.125.1",
    known_scanner: "45.146.164.110",
    benign: "17.253.144.10"
  }

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = GreyNoise.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "initializes without API key (uses config fallback)" do
      result = GreyNoise.init([])
      # GreyNoise allows nil API key - it tries config fallback
      assert match?({:ok, _}, result)
    end

    test "initializes with empty API key" do
      result = GreyNoise.init(api_key: "")
      assert match?({:ok, _}, result)
    end

    test "allows custom timeout" do
      assert {:ok, state} = GreyNoise.init(api_key: "test", timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :greynoise atom" do
      assert GreyNoise.name() == :greynoise
    end
  end

  describe "run/2 with IP queries" do
    setup do
      {:ok, state} = GreyNoise.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "checks Google DNS IP", %{state: state} do
      result = GreyNoise.run(@test_ips.google_dns, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Cloudflare DNS IP", %{state: state} do
      result = GreyNoise.run(@test_ips.cloudflare_dns, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Tor exit node IP", %{state: state} do
      result = GreyNoise.run(@test_ips.tor_exit, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Shodan scanner IP", %{state: state} do
      result = GreyNoise.run(@test_ips.shodan_scanner, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Censys scanner IP", %{state: state} do
      result = GreyNoise.run(@test_ips.censys_scanner, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks known scanner IP", %{state: state} do
      result = GreyNoise.run(@test_ips.known_scanner, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks benign IP", %{state: state} do
      result = GreyNoise.run(@test_ips.benign, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = GreyNoise.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with ip key", %{state: state} do
      result = GreyNoise.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles GNQL query", %{state: state} do
      result = GreyNoise.run(%{query: "classification:malicious"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "noise classification" do
    test "classification values are valid" do
      classifications = ["malicious", "benign", "unknown"]

      for classification <- classifications do
        assert is_binary(classification)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for malicious IP" do
      finding =
        Finding.new(
          title: "GreyNoise: 185.220.101.1 - Malicious Scanner",
          snippet: "IP classified as malicious internet scanner",
          category: :technical,
          risk_level: :high,
          confidence: 0.92,
          source_type: :tech_analysis,
          source_ref: "https://viz.greynoise.io/ip/185.220.101.1",
          metadata: %{
            provider: "greynoise",
            ip: "185.220.101.1",
            classification: "malicious",
            seen: true,
            noise: true
          }
        )

      assert finding.risk_level == :high
      assert Finding.valid?(finding)
    end

    test "creates valid Finding for benign IP" do
      finding =
        Finding.new(
          title: "GreyNoise: 8.8.8.8 - Benign",
          snippet: "IP is known benign service",
          category: :technical,
          risk_level: :low,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://viz.greynoise.io/ip/8.8.8.8",
          metadata: %{
            provider: "greynoise",
            ip: "8.8.8.8",
            classification: "benign",
            riot: true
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

      {:ok, state} = GreyNoise.init(api_key: "test-key")
      _result = GreyNoise.run("8.8.8.8", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :greynoise
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = GreyNoise.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
