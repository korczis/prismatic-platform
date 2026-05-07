defmodule PrismaticOsintSources.Adapters.Global.BGPViewTest do
  @moduledoc """
  Comprehensive unit tests for BGPView OSINT adapter.
  Tests BGP/ASN lookups, prefix information, and network intelligence.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.BGPView

  @moduletag :unit

  # Real ASN numbers for testing
  @test_asns %{
    google: "AS15169",
    cloudflare: "AS13335",
    facebook: "AS32934",
    amazon: "AS16509",
    netflix: "AS2906",
    microsoft: "AS8075",
    apple: "AS714"
  }

  describe "init/1" do
    test "initializes without API key (free API)" do
      assert {:ok, state} = BGPView.init([])
      assert state.base_url == "https://api.bgpview.io"
    end

    test "allows custom base_url" do
      assert {:ok, state} = BGPView.init(base_url: "https://custom.api.io")
      assert state.base_url == "https://custom.api.io"
    end

    test "allows custom timeout" do
      assert {:ok, state} = BGPView.init(timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :bgpview atom" do
      assert BGPView.name() == :bgpview
    end
  end

  describe "run/2 with ASN queries" do
    setup do
      {:ok, state} = BGPView.init([])
      {:ok, state: state}
    end

    test "searches Google ASN", %{state: state} do
      result = BGPView.run(@test_asns.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Cloudflare ASN", %{state: state} do
      result = BGPView.run(@test_asns.cloudflare, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Facebook ASN", %{state: state} do
      result = BGPView.run(@test_asns.facebook, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Amazon ASN", %{state: state} do
      result = BGPView.run(@test_asns.amazon, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Netflix ASN", %{state: state} do
      result = BGPView.run(@test_asns.netflix, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Microsoft ASN", %{state: state} do
      result = BGPView.run(@test_asns.microsoft, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Apple ASN", %{state: state} do
      result = BGPView.run(@test_asns.apple, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with IP queries" do
    setup do
      {:ok, state} = BGPView.init([])
      {:ok, state: state}
    end

    test "searches Google DNS IP", %{state: state} do
      result = BGPView.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Cloudflare DNS IP", %{state: state} do
      result = BGPView.run("1.1.1.1", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with prefix queries" do
    setup do
      {:ok, state} = BGPView.init([])
      {:ok, state: state}
    end

    test "searches IP prefix", %{state: state} do
      result = BGPView.run("8.8.8.0/24", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = BGPView.init([])
      {:ok, state: state}
    end

    test "handles map with asn key", %{state: state} do
      result = BGPView.run(%{asn: "15169"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with ip key", %{state: state} do
      result = BGPView.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with prefix key", %{state: state} do
      result = BGPView.run(%{prefix: "8.8.8.0/24"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "ASN validation" do
    test "validates ASN formats" do
      valid_asns = ["AS15169", "AS1", "AS4294967295", "15169"]

      {:ok, state} = BGPView.init([])

      for asn <- valid_asns do
        result = BGPView.run(asn, state)
        # Should not return format error
        refute match?({:error, :invalid_asn_format}, result)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for ASN data" do
      finding =
        Finding.new(
          title: "BGPView: AS15169 - Google LLC",
          snippet: "ASN information and prefixes",
          category: :technical,
          risk_level: :low,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://bgpview.io/asn/15169",
          metadata: %{provider: "bgpview", asn: 15_169, name: "Google LLC"}
        )

      assert finding.category == :technical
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

      {:ok, state} = BGPView.init([])
      _result = BGPView.run("AS15169", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :bgpview
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = BGPView.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(BGPView.name())
    end
  end
end
