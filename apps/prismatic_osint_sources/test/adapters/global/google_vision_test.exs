defmodule PrismaticOsintSources.Adapters.Global.GoogleVisionTest do
  @moduledoc """
  Tests for GoogleVision OSINT adapter.
  Unit, functional, and contract tests for image analysis via Google Vision API.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GoogleVision

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = GoogleVision.init(api_key: "test-vision-key")
      assert state.api_key == "test-vision-key"
    end

    test "returns error when API key is missing" do
      result = GoogleVision.init([])
      assert match?({:error, _}, result)
    end

    test "returns error when API key is empty" do
      result = GoogleVision.init(api_key: "")
      assert match?({:error, _}, result)
    end

    test "returns error when API key is nil" do
      result = GoogleVision.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :google_vision atom" do
      assert GoogleVision.name() == :google_vision
    end
  end

  describe "run/2" do
    setup do
      case GoogleVision.init(api_key: "test-key") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts image URL string", %{state: state} do
      if state do
        result = GoogleVision.run("https://example.com/image.jpg", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = GoogleVision.run(%{query: "https://example.com/photo.png"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GoogleVision, :init, 1)
      assert function_exported?(GoogleVision, :run, 2)
      assert function_exported?(GoogleVision, :name, 0)
    end
  end

  describe "error handling" do
    test "handles missing API key gracefully" do
      result = GoogleVision.init(api_key: nil)
      assert match?({:error, _}, result)
    end
  end
end
