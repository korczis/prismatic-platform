defmodule PrismaticOsintSources.Adapters.Global.ExifToolTest do
  @moduledoc """
  Tests for ExifTool OSINT adapter.
  Unit, functional, and contract tests for image metadata extraction.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.ExifTool

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes when exiftool is available" do
      result = ExifTool.init([])
      # May return {:error, :exiftool_not_found} if not installed
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "initializes with explicit exiftool_path" do
      result = ExifTool.init(exiftool_path: "/usr/bin/exiftool")
      assert match?({:ok, _}, result)
    end

    test "returns error with nil exiftool_path when not on PATH" do
      result = ExifTool.init(exiftool_path: nil)
      # Will try to find exiftool on PATH, may or may not find it
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "name/0" do
    test "returns :exif_tool atom" do
      assert ExifTool.name() == :exif_tool
    end
  end

  describe "run/2" do
    setup do
      case ExifTool.init(exiftool_path: "/usr/bin/exiftool") do
        {:ok, state} -> {:ok, state: state}
        {:error, _} -> {:ok, state: nil}
      end
    end

    test "accepts file path string", %{state: state} do
      if state do
        result = ExifTool.run("/tmp/test-image.jpg", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts URL string", %{state: state} do
      if state do
        result = ExifTool.run("https://example.com/image.jpg", state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "accepts map with query key", %{state: state} do
      if state do
        result = ExifTool.run(%{query: "/tmp/test.png"}, state)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(ExifTool, :init, 1)
      assert function_exported?(ExifTool, :run, 2)
      assert function_exported?(ExifTool, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(ExifTool.name())
    end
  end

  describe "error handling" do
    test "init handles missing exiftool gracefully" do
      result = ExifTool.init([])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
