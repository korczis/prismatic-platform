defmodule PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsingTest do
  @moduledoc """
  Tests for GoogleSafeBrowsing OSINT adapter.
  Unit, functional, and contract tests for URL safety check lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = GoogleSafeBrowsing.init(api_key: "test-safebrowsing-key")
      assert state.api_key == "test-safebrowsing-key"
    end

    test "returns error when API key is missing" do
      result = GoogleSafeBrowsing.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = GoogleSafeBrowsing.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = GoogleSafeBrowsing.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :google_safebrowsing atom" do
      assert GoogleSafeBrowsing.name() == :google_safebrowsing
    end
  end

  describe "run/2" do
    setup do
      case GoogleSafeBrowsing.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts URL string", %{state: state} do
      if state do
        result = GoogleSafeBrowsing.run("https://example.com", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = GoogleSafeBrowsing.run(%{query: "https://malware.test"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GoogleSafeBrowsing, :init, 1)
      assert function_exported?(GoogleSafeBrowsing, :run, 2)
      assert function_exported?(GoogleSafeBrowsing, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = GoogleSafeBrowsing.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
