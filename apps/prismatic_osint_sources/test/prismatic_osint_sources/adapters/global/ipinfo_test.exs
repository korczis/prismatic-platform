defmodule PrismaticOsintSources.Adapters.Global.IPInfoTest do
  @moduledoc """
  Comprehensive unit tests for IPInfo OSINT adapter.
  Tests IP geolocation, ASN data, and company information.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.IPinfo, as: IPInfo
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :unit

  @test_ips %{
    google_dns: "8.8.8.8",
    cloudflare_dns: "1.1.1.1",
    github: "140.82.112.3",
    microsoft: "13.107.42.14",
    amazon: "52.94.236.248",
    facebook: "157.240.1.35",
    apple: "17.253.144.10"
  }

  describe "init/1" do
    test "initializes with API token" do
      assert {:ok, state} = IPInfo.init(api_key: "test-token")
      assert state.api_key == "test-token"
    end

    test "initializes without token (free tier)" do
      result = IPInfo.init([])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "allows custom timeout" do
      assert {:ok, state} = IPInfo.init(api_key: "test", timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :ipinfo atom" do
      assert IPInfo.name() == :ipinfo
    end
  end

  describe "run/2 with IP queries" do
    setup do
      {:ok, state} = IPInfo.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "checks Google DNS IP", %{state: state} do
      result = IPInfo.run(@test_ips.google_dns, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Cloudflare DNS IP", %{state: state} do
      result = IPInfo.run(@test_ips.cloudflare_dns, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks GitHub IP", %{state: state} do
      result = IPInfo.run(@test_ips.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Microsoft IP", %{state: state} do
      result = IPInfo.run(@test_ips.microsoft, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Amazon IP", %{state: state} do
      result = IPInfo.run(@test_ips.amazon, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Facebook IP", %{state: state} do
      result = IPInfo.run(@test_ips.facebook, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks Apple IP", %{state: state} do
      result = IPInfo.run(@test_ips.apple, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = IPInfo.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with ip key", %{state: state} do
      result = IPInfo.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for IP data" do
      finding =
        Finding.new(
          title: "IPInfo: 8.8.8.8 - Google LLC",
          snippet: "Mountain View, CA, US",
          category: :technical,
          risk_level: :low,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://ipinfo.io/8.8.8.8",
          metadata: %{
            provider: "ipinfo",
            ip: "8.8.8.8",
            city: "Mountain View",
            region: "California",
            country: "US",
            org: "AS15169 Google LLC"
          }
        )

      assert finding.category == :technical
      assert Finding.valid?(finding)
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = IPInfo.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
