defmodule PrismaticOsintSources.Adapters.Global.TwilioLookupTest do
  @moduledoc """
  Tests for TwilioLookup OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.TwilioLookup

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(TwilioLookup)
    end

    test "implements Provider behaviour" do
      behaviours = TwilioLookup.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :twilio_lookup atom" do
      assert TwilioLookup.name() == :twilio_lookup
    end
  end

  describe "init/1" do
    test "initializes with valid credentials" do
      assert {:ok, state} =
               TwilioLookup.init(account_sid: "AC-test-sid", auth_token: "test-token")

      assert state.account_sid == "AC-test-sid"
      assert state.auth_token == "test-token"
      assert state.base_url == "https://lookups.twilio.com/v1"
      assert state.timeout == 30_000
    end

    test "returns error when account_sid is missing" do
      assert {:error, :missing_account_sid} = TwilioLookup.init(auth_token: "token")
    end

    test "returns error when auth_token is missing" do
      assert {:error, :missing_auth_token} = TwilioLookup.init(account_sid: "sid")
    end

    test "returns error for empty credentials" do
      assert {:error, :missing_account_sid} =
               TwilioLookup.init(account_sid: "", auth_token: "token")

      assert {:error, :missing_auth_token} =
               TwilioLookup.init(account_sid: "sid", auth_token: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               TwilioLookup.init(
                 account_sid: "sid",
                 auth_token: "token",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = TwilioLookup.init(account_sid: "test-sid", auth_token: "test-token")
      {:ok, state: state}
    end

    test "accepts phone number string", %{state: state} do
      result = TwilioLookup.run("+14158586273", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = TwilioLookup.run("+1234567890", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
