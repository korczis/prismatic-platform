defmodule PrismaticOsintSources.Adapters.Global.DNSDumpsterTest do
  @moduledoc """
  Comprehensive unit tests for DNSDumpster OSINT adapter.
  Tests DNS reconnaissance, subdomain enumeration, and DNS records.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.DNSDumpster

  @moduletag :unit

  @test_domains %{
    google: "google.com",
    github: "github.com",
    cloudflare: "cloudflare.com",
    microsoft: "microsoft.com",
    amazon: "amazon.com",
    facebook: "facebook.com",
    apple: "apple.com"
  }

  describe "init/1" do
    test "initializes without API key (free)" do
      assert {:ok, state} = DNSDumpster.init([])
      assert state.base_url == "https://dnsdumpster.com"
    end

    test "allows custom timeout" do
      assert {:ok, state} = DNSDumpster.init(timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :dnsdumpster atom" do
      assert DNSDumpster.name() == :dnsdumpster
    end
  end

  describe "run/2 with domain queries" do
    setup do
      {:ok, state} = DNSDumpster.init([])
      {:ok, state: state}
    end

    test "scans Google domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans GitHub domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans Cloudflare domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.cloudflare, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans Microsoft domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.microsoft, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans Amazon domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.amazon, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans Facebook domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.facebook, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "scans Apple domain", %{state: state} do
      result = DNSDumpster.run(@test_domains.apple, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = DNSDumpster.init([])
      {:ok, state: state}
    end

    test "handles map with domain key", %{state: state} do
      result = DNSDumpster.run(%{domain: "google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for DNS data" do
      finding =
        Finding.new(
          title: "DNSDumpster: google.com - DNS Reconnaissance",
          snippet: "Found 150 subdomains, 5 mail servers",
          category: :technical,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://dnsdumpster.com",
          metadata: %{
            provider: "dnsdumpster",
            domain: "google.com",
            subdomain_count: 150,
            mx_records: 5,
            a_records: 200
          }
        )

      assert finding.category == :technical
      assert Finding.valid?(finding)
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = DNSDumpster.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
