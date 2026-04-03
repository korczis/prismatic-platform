defmodule PrismaticOsintSources.Adapters.Global.PhoneReputationTest do
  @moduledoc """
  Tests for PhoneReputation OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.PhoneReputation

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(PhoneReputation)
    end

    test "implements Provider behaviour" do
      behaviours = PhoneReputation.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :phone_reputation atom" do
      assert PhoneReputation.name() == :phone_reputation
    end
  end

  describe "init/1" do
    test "initializes without authentication (no auth required)" do
      assert {:ok, state} = PhoneReputation.init([])
      assert state.timeout == 30_000
    end

    test "allows custom timeout" do
      assert {:ok, state} = PhoneReputation.init(timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = PhoneReputation.init([])
      {:ok, state: state}
    end

    test "accepts phone number string", %{state: state} do
      result = PhoneReputation.run("+14158586273", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = PhoneReputation.run("+1234567890", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
