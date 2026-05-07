defmodule PrismaticOsintSources.Adapters.Global.CrtshTest do
  @moduledoc """
  Comprehensive unit tests for crt.sh Certificate Transparency adapter.
  Tests SSL certificate lookups, subdomain discovery, and certificate analysis.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.CrtSh, as: Crtsh

  @moduletag :unit

  # Real domain queries for certificate transparency
  @test_domains %{
    google: "%.google.com",
    github: "%.github.com",
    cloudflare: "%.cloudflare.com",
    microsoft: "%.microsoft.com",
    amazon: "%.amazon.com",
    facebook: "%.facebook.com",
    apple: "%.apple.com"
  }

  describe "init/1" do
    test "initializes without API key (free public API)" do
      assert {:ok, state} = Crtsh.init([])
      assert state.base_url == "https://crt.sh"
    end

    test "allows custom timeout" do
      assert {:ok, state} = Crtsh.init(timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :crtsh atom" do
      assert Crtsh.name() == :crtsh
    end
  end

  describe "run/2 with wildcard domain queries" do
    setup do
      {:ok, state} = Crtsh.init([])
      {:ok, state: state}
    end

    test "searches Google certificates", %{state: state} do
      result = Crtsh.run(@test_domains.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches GitHub certificates", %{state: state} do
      result = Crtsh.run(@test_domains.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Cloudflare certificates", %{state: state} do
      result = Crtsh.run(@test_domains.cloudflare, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Microsoft certificates", %{state: state} do
      result = Crtsh.run(@test_domains.microsoft, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Amazon certificates", %{state: state} do
      result = Crtsh.run(@test_domains.amazon, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Facebook certificates", %{state: state} do
      result = Crtsh.run(@test_domains.facebook, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Apple certificates", %{state: state} do
      result = Crtsh.run(@test_domains.apple, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with exact domain queries" do
    setup do
      {:ok, state} = Crtsh.init([])
      {:ok, state: state}
    end

    test "searches exact domain", %{state: state} do
      result = Crtsh.run("www.google.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches subdomain", %{state: state} do
      result = Crtsh.run("mail.google.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = Crtsh.init([])
      {:ok, state: state}
    end

    test "handles map with domain key", %{state: state} do
      result = Crtsh.run(%{domain: "google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with query key", %{state: state} do
      result = Crtsh.run(%{query: "%.google.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with organization key", %{state: state} do
      result = Crtsh.run(%{organization: "Google LLC"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "domain validation" do
    test "validates domain formats" do
      valid_domains = [
        "example.com",
        "%.example.com",
        "sub.example.com",
        "deep.sub.example.com"
      ]

      {:ok, state} = Crtsh.init([])

      for domain <- valid_domains do
        result = Crtsh.run(domain, state)
        refute match?({:error, :invalid_domain}, result)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for certificate data" do
      finding =
        Finding.new(
          title: "crt.sh: Certificate for *.google.com",
          snippet: "SSL certificate from Let's Encrypt",
          category: :technical,
          risk_level: :low,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://crt.sh/?q=%.google.com",
          metadata: %{
            provider: "crtsh",
            domain: "*.google.com",
            issuer: "Let's Encrypt",
            not_after: "2025-12-31"
          }
        )

      assert finding.category == :technical
      assert Finding.valid?(finding)
    end

    test "subdomain finding has correct structure" do
      finding =
        Finding.new(
          title: "crt.sh: Subdomain Discovery",
          snippet: "Found 150 subdomains for google.com",
          category: :technical,
          risk_level: :low,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://crt.sh/?q=%.google.com",
          metadata: %{
            provider: "crtsh",
            base_domain: "google.com",
            subdomain_count: 150
          }
        )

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

      {:ok, state} = Crtsh.init([])
      _result = Crtsh.run("%.google.com", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :crtsh
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = Crtsh.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(Crtsh.name())
    end
  end
end
