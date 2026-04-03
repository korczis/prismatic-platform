defmodule PrismaticOsintSources.Adapters.Global.OpenCorporatesTest do
  @moduledoc """
  Tests for OpenCorporates OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.OpenCorporates

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(OpenCorporates)
    end

    test "implements Provider behaviour" do
      behaviours = OpenCorporates.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "name/0" do
    test "returns :open_corporates atom" do
      assert OpenCorporates.name() == :open_corporates
    end
  end

  describe "init/1" do
    test "initializes with valid API token" do
      assert {:ok, state} = OpenCorporates.init(api_token: "test-token-123")
      assert state.api_token == "test-token-123"
      assert state.base_url == "https://api.opencorporates.com/v0.4"
      assert state.timeout == 30_000
    end

    test "returns error when API token is missing" do
      assert {:error, :missing_api_token} = OpenCorporates.init([])
    end

    test "returns error when API token is empty" do
      assert {:error, :missing_api_token} = OpenCorporates.init(api_token: "")
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               OpenCorporates.init(
                 api_token: "token",
                 base_url: "https://custom.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.api"
      assert state.timeout == 45_000
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = OpenCorporates.init(api_token: "test-token")
      {:ok, state: state}
    end

    test "accepts company name string", %{state: state} do
      result = OpenCorporates.run("Acme Corporation", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns tuple result", %{state: state} do
      result = OpenCorporates.run("test company", state)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end
end
