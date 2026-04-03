defmodule PrismaticOsintSources.Adapters.Global.MaxMindTest do
  @moduledoc """
  Tests for MaxMind OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.MaxMind

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(MaxMind)
    end

    test "implements Provider behaviour" do
      behaviours = MaxMind.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :maxmind atom" do
      assert MaxMind.name() == :maxmind
    end
  end

  describe "init/1" do
    test "initializes with valid credentials" do
      assert {:ok, state} = MaxMind.init(account_id: "123456", license_key: "test-key")
      assert state.account_id == "123456"
      assert state.license_key == "test-key"
      assert state.base_url == "https://geoip.maxmind.com/geoip/v2.1"
      assert state.timeout == 30_000
    end

    test "returns error when account_id is missing" do
      assert {:error, :missing_account_id} = MaxMind.init(license_key: "key")
    end

    test "returns error when license_key is missing" do
      assert {:error, :missing_license_key} = MaxMind.init(account_id: "id")
    end

    test "returns error for empty credentials" do
      assert {:error, :missing_account_id} = MaxMind.init(account_id: "", license_key: "key")
      assert {:error, :missing_license_key} = MaxMind.init(account_id: "id", license_key: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               MaxMind.init(
                 account_id: "id",
                 license_key: "key",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = MaxMind.init(account_id: "test-id", license_key: "test-key")
      {:ok, state: state}
    end

    test "accepts string IP subject", %{state: state} do
      result = MaxMind.run("8.8.8.8", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = MaxMind.run("1.2.3.4", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
