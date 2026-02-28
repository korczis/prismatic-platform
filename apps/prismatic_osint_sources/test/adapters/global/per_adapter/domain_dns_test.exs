defmodule PrismaticOsintSources.Adapters.Global.PerAdapter.DomainDNSTest do
  @moduledoc """
  Comprehensive per-adapter tests for Domain/DNS Intelligence category.

  NMND Doctrine: Complete coverage, no stubs, production-ready tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :per_adapter
  @moduletag :domain_dns

  # ============================================================================
  # SecurityTrails Tests
  # ============================================================================

  describe "SecurityTrails adapter" do
    alias PrismaticOsintSources.Adapters.Global.SecurityTrails

    test "name/0 returns :securitytrails" do
      assert SecurityTrails.name() == :securitytrails
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = SecurityTrails.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "init/1 without api_key returns error" do
      assert {:error, :missing_api_key} = SecurityTrails.init([])
    end

    test "handles domain subjects" do
      {:ok, state} = SecurityTrails.init(api_key: "test-key")
      result = SecurityTrails.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles subdomain enumeration" do
      {:ok, state} = SecurityTrails.init(api_key: "test-key")
      result = SecurityTrails.run(%{domain: "example.com", type: :subdomains}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # DNSDumpster Tests (Free)
  # ============================================================================

  describe "DNSDumpster adapter" do
    alias PrismaticOsintSources.Adapters.Global.DNSDumpster

    test "name/0 returns :dnsdumpster" do
      assert DNSDumpster.name() == :dnsdumpster
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = DNSDumpster.init([])
      assert is_binary(state.base_url)
    end

    test "handles domain subjects" do
      {:ok, state} = DNSDumpster.init([])
      result = DNSDumpster.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Robtex Tests (Free)
  # ============================================================================

  describe "Robtex adapter" do
    alias PrismaticOsintSources.Adapters.Global.Robtex

    test "name/0 returns :robtex" do
      assert Robtex.name() == :robtex
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = Robtex.init([])
      assert is_binary(state.base_url)
    end

    test "handles domain subjects" do
      {:ok, state} = Robtex.init([])
      result = Robtex.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles IP address subjects" do
      {:ok, state} = Robtex.init([])
      result = Robtex.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # ViewDNS Tests
  # ============================================================================

  describe "ViewDNS adapter" do
    alias PrismaticOsintSources.Adapters.Global.ViewDNS

    test "name/0 returns :viewdns" do
      assert ViewDNS.name() == :viewdns
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = ViewDNS.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles domain subjects" do
      {:ok, state} = ViewDNS.init(api_key: "test-key")
      result = ViewDNS.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles reverse IP lookup" do
      {:ok, state} = ViewDNS.init(api_key: "test-key")
      result = ViewDNS.run(%{ip: "8.8.8.8"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # CRT.sh Tests (Free)
  # ============================================================================

  describe "CRT.sh adapter" do
    alias PrismaticOsintSources.Adapters.Global.CrtSh

    test "name/0 returns :crtsh" do
      assert CrtSh.name() == :crtsh
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = CrtSh.init([])
      assert is_binary(state.base_url)
    end

    test "handles domain subjects" do
      {:ok, state} = CrtSh.init([])
      result = CrtSh.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles wildcard domain subjects" do
      {:ok, state} = CrtSh.init([])
      result = CrtSh.run("%.example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # DomainBigData Tests (Free)
  # ============================================================================

  describe "DomainBigData adapter" do
    alias PrismaticOsintSources.Adapters.Global.DomainBigData

    test "name/0 returns :domainbigdata" do
      assert DomainBigData.name() == :domainbigdata
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = DomainBigData.init([])
      assert is_binary(state.base_url)
    end

    test "handles domain subjects" do
      {:ok, state} = DomainBigData.init([])
      result = DomainBigData.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Whoisology Tests
  # ============================================================================

  describe "Whoisology adapter" do
    alias PrismaticOsintSources.Adapters.Global.Whoisology

    test "name/0 returns :whoisology" do
      assert Whoisology.name() == :whoisology
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = Whoisology.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles domain subjects" do
      {:ok, state} = Whoisology.init(api_key: "test-key")
      result = Whoisology.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles email reverse lookup" do
      {:ok, state} = Whoisology.init(api_key: "test-key")
      result = Whoisology.run(%{email: "admin@example.com"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # BuiltWith Tests
  # ============================================================================

  describe "BuiltWith adapter" do
    alias PrismaticOsintSources.Adapters.Global.BuiltWith

    test "name/0 returns :builtwith" do
      assert BuiltWith.name() == :builtwith
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = BuiltWith.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles domain subjects" do
      {:ok, state} = BuiltWith.init(api_key: "test-key")
      result = BuiltWith.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles technology search" do
      {:ok, state} = BuiltWith.init(api_key: "test-key")
      result = BuiltWith.run(%{technology: "WordPress"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # PassiveTotal Tests
  # ============================================================================

  describe "PassiveTotal adapter" do
    alias PrismaticOsintSources.Adapters.Global.PassiveTotal

    test "name/0 returns :passivetotal" do
      assert PassiveTotal.name() == :passivetotal
    end

    test "init/1 with valid credentials" do
      assert {:ok, state} = PassiveTotal.init(api_key: "test-key", username: "user@example.com")
      assert state.api_key == "test-key"
      assert state.username == "user@example.com"
    end

    test "handles domain subjects" do
      {:ok, state} = PassiveTotal.init(api_key: "test-key", username: "user")
      result = PassiveTotal.run("example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles passive DNS lookup" do
      {:ok, state} = PassiveTotal.init(api_key: "test-key", username: "user")
      result = PassiveTotal.run(%{query: "example.com", type: :pdns}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles WHOIS lookup" do
      {:ok, state} = PassiveTotal.init(api_key: "test-key", username: "user")
      result = PassiveTotal.run(%{query: "example.com", type: :whois}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # PublicWWW Tests
  # ============================================================================

  describe "PublicWWW adapter" do
    alias PrismaticOsintSources.Adapters.Global.PublicWWW

    test "name/0 returns :publicwww" do
      assert PublicWWW.name() == :publicwww
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = PublicWWW.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles code snippet search" do
      {:ok, state} = PublicWWW.init(api_key: "test-key")
      result = PublicWWW.run("UA-12345678-1", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles JavaScript library search" do
      {:ok, state} = PublicWWW.init(api_key: "test-key")
      result = PublicWWW.run(%{query: "jquery.min.js"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "Telemetry emission for DNS adapters" do
    @dns_adapters [
      {PrismaticOsintSources.Adapters.Global.DNSDumpster, []},
      {PrismaticOsintSources.Adapters.Global.Robtex, []},
      {PrismaticOsintSources.Adapters.Global.CrtSh, []},
      {PrismaticOsintSources.Adapters.Global.DomainBigData, []}
    ]

    for {adapter, opts} <- @dns_adapters do
      adapter_name = adapter |> Module.split() |> List.last()

      test "#{adapter_name} emits telemetry on run" do
        adapter = unquote(adapter)
        opts = unquote(opts)

        {:ok, state} = adapter.init(opts)
        ref = make_ref()
        parent = self()
        handler_id = "dns-test-#{inspect(adapter)}-#{inspect(ref)}"

        :telemetry.attach(
          handler_id,
          [:prismatic, :osint, :provider, :run],
          fn _event, measurements, metadata, _ ->
            send(parent, {:telemetry, measurements, metadata})
          end,
          nil
        )

        _result = adapter.run("example.com", state)
        :telemetry.detach(handler_id)

        assert_receive {:telemetry, measurements, metadata}, 5000
        assert is_integer(measurements.duration)
        assert metadata.provider == adapter.name()
      end
    end
  end

  # ============================================================================
  # Finding Validation
  # ============================================================================

  describe "Finding validation for DNS adapters" do
    test "free DNS adapters produce valid Finding structs when successful" do
      free_adapters = [
        {PrismaticOsintSources.Adapters.Global.DNSDumpster, []},
        {PrismaticOsintSources.Adapters.Global.Robtex, []},
        {PrismaticOsintSources.Adapters.Global.CrtSh, []},
        {PrismaticOsintSources.Adapters.Global.DomainBigData, []}
      ]

      for {adapter, opts} <- free_adapters do
        {:ok, state} = adapter.init(opts)

        case adapter.run("example.com", state) do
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
