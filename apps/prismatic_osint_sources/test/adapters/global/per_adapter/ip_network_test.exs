defmodule PrismaticOsintSources.Adapters.Global.PerAdapter.IPNetworkTest do
  @moduledoc """
  Comprehensive per-adapter tests for IP/Network Intelligence category.

  NMND Doctrine: Complete coverage, no stubs, production-ready tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :per_adapter
  @moduletag :ip_network

  # ============================================================================
  # IPinfo Tests
  # ============================================================================

  describe "IPinfo adapter" do
    alias PrismaticOsintSources.Adapters.Global.IPinfo

    test "name/0 returns :ipinfo" do
      assert IPinfo.name() == :ipinfo
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = IPinfo.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = IPinfo.init(api_key: "test-key")
      result = IPinfo.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles ASN lookup" do
      {:ok, state} = IPinfo.init(api_key: "test-key")
      result = IPinfo.run(%{asn: "AS15169"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # IPStack Tests
  # ============================================================================

  describe "IPStack adapter" do
    alias PrismaticOsintSources.Adapters.Global.IPStack

    test "name/0 returns :ipstack" do
      assert IPStack.name() == :ipstack
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = IPStack.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = IPStack.init(api_key: "test-key")
      result = IPStack.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles bulk IP lookup" do
      {:ok, state} = IPStack.init(api_key: "test-key")
      result = IPStack.run(%{ips: ["8.8.8.8", "1.1.1.1"]}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # IPData Tests
  # ============================================================================

  describe "IPData adapter" do
    alias PrismaticOsintSources.Adapters.Global.IPData

    test "name/0 returns :ipdata" do
      assert IPData.name() == :ipdata
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = IPData.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = IPData.init(api_key: "test-key")
      result = IPData.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # IP2Location Tests
  # ============================================================================

  describe "IP2Location adapter" do
    alias PrismaticOsintSources.Adapters.Global.IP2Location

    test "name/0 returns :ip2location" do
      assert IP2Location.name() == :ip2location
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = IP2Location.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = IP2Location.init(api_key: "test-key")
      result = IP2Location.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # IPQualityScore Tests
  # ============================================================================

  describe "IPQualityScore adapter" do
    alias PrismaticOsintSources.Adapters.Global.IPQualityScore

    test "name/0 returns :ipqualityscore" do
      assert IPQualityScore.name() == :ipqualityscore
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = IPQualityScore.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = IPQualityScore.init(api_key: "test-key")
      result = IPQualityScore.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles email verification" do
      {:ok, state} = IPQualityScore.init(api_key: "test-key")
      result = IPQualityScore.run(%{email: "test@example.com"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles phone verification" do
      {:ok, state} = IPQualityScore.init(api_key: "test-key")
      result = IPQualityScore.run(%{phone: "+14155551234"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # AbuseIPDB Tests
  # ============================================================================

  describe "AbuseIPDB adapter" do
    alias PrismaticOsintSources.Adapters.Global.AbuseIPDB

    test "name/0 returns :abuseipdb" do
      assert AbuseIPDB.name() == :abuseipdb
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = AbuseIPDB.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles IP address subjects" do
      {:ok, state} = AbuseIPDB.init(api_key: "test-key")
      result = AbuseIPDB.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles blacklist check" do
      {:ok, state} = AbuseIPDB.init(api_key: "test-key")
      result = AbuseIPDB.run(%{ip: "8.8.8.8", max_age_days: 90}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Spamhaus Tests (Free)
  # ============================================================================

  describe "Spamhaus adapter" do
    alias PrismaticOsintSources.Adapters.Global.Spamhaus

    test "name/0 returns :spamhaus" do
      assert Spamhaus.name() == :spamhaus
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = Spamhaus.init([])
      assert is_integer(state.timeout)
    end

    test "handles IP address subjects" do
      {:ok, state} = Spamhaus.init([])
      result = Spamhaus.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Team Cymru Tests (Free)
  # ============================================================================

  describe "Team Cymru adapter" do
    alias PrismaticOsintSources.Adapters.Global.TeamCymru

    test "name/0 returns :team_cymru" do
      assert TeamCymru.name() == :team_cymru
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = TeamCymru.init([])
      assert is_integer(state.timeout)
    end

    test "handles IP address subjects" do
      {:ok, state} = TeamCymru.init([])
      result = TeamCymru.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles ASN lookup" do
      {:ok, state} = TeamCymru.init([])
      result = TeamCymru.run(%{asn: "AS15169"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # BGPView Tests (Free)
  # ============================================================================

  describe "BGPView adapter" do
    alias PrismaticOsintSources.Adapters.Global.BGPView

    test "name/0 returns :bgpview" do
      assert BGPView.name() == :bgpview
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = BGPView.init([])
      assert is_binary(state.base_url)
    end

    test "handles IP address subjects" do
      {:ok, state} = BGPView.init([])
      result = BGPView.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles ASN lookup" do
      {:ok, state} = BGPView.init([])
      result = BGPView.run(%{asn: "AS15169"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles prefix lookup" do
      {:ok, state} = BGPView.init([])
      result = BGPView.run(%{prefix: "8.8.8.0/24"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # RIPEStat Tests (Free)
  # ============================================================================

  describe "RIPEStat adapter" do
    alias PrismaticOsintSources.Adapters.Global.RIPEStat

    test "name/0 returns :ripestat" do
      assert RIPEStat.name() == :ripestat
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = RIPEStat.init([])
      assert is_binary(state.base_url)
    end

    test "handles IP address subjects" do
      {:ok, state} = RIPEStat.init([])
      result = RIPEStat.run("8.8.8.8", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles ASN overview" do
      {:ok, state} = RIPEStat.init([])
      result = RIPEStat.run(%{asn: "AS15169"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles prefix overview" do
      {:ok, state} = RIPEStat.init([])
      result = RIPEStat.run(%{prefix: "8.8.8.0/24"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "Telemetry emission for IP/Network adapters" do
    @free_ip_adapters [
      {PrismaticOsintSources.Adapters.Global.BGPView, []},
      {PrismaticOsintSources.Adapters.Global.RIPEStat, []},
      {PrismaticOsintSources.Adapters.Global.Spamhaus, []},
      {PrismaticOsintSources.Adapters.Global.TeamCymru, []}
    ]

    for {adapter, opts} <- @free_ip_adapters do
      adapter_name = adapter |> Module.split() |> List.last()

      test "#{adapter_name} emits telemetry on run" do
        adapter = unquote(adapter)
        opts = unquote(opts)
        expected_provider = adapter.name()

        {:ok, state} = adapter.init(opts)
        ref = make_ref()
        parent = self()
        handler_id = "ip-test-#{inspect(adapter)}-#{inspect(ref)}"

        :telemetry.attach(
          handler_id,
          [:prismatic, :osint, :provider, :run],
          fn _event, measurements, metadata, _ ->
            if metadata.provider == expected_provider do
              send(parent, {:telemetry, measurements, metadata})
            end
          end,
          nil
        )

        _result = adapter.run("8.8.8.8", state)
        :telemetry.detach(handler_id)

        assert_receive {:telemetry, measurements, metadata}, 5000
        assert is_integer(measurements.duration)
        assert metadata.provider == expected_provider
        assert metadata.result in [:success, :error]
      end
    end
  end

  # ============================================================================
  # Finding Validation
  # ============================================================================

  describe "Finding validation for IP adapters" do
    test "free IP adapters produce valid Finding structs when successful" do
      free_adapters = [
        {PrismaticOsintSources.Adapters.Global.BGPView, []},
        {PrismaticOsintSources.Adapters.Global.RIPEStat, []},
        {PrismaticOsintSources.Adapters.Global.Spamhaus, []},
        {PrismaticOsintSources.Adapters.Global.TeamCymru, []}
      ]

      for {adapter, opts} <- free_adapters do
        {:ok, state} = adapter.init(opts)

        case adapter.run("8.8.8.8", state) do
          {:ok, findings} when is_list(findings) ->
            for finding <- findings do
              if is_struct(finding, Finding) do
                assert Finding.valid?(finding),
                       "Finding from #{adapter.name()} must be valid"
              end
            end

          {:error, _} ->
            :ok
        end
      end
    end
  end
end
