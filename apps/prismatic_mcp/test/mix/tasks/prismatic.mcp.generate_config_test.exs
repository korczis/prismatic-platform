defmodule Mix.Tasks.Prismatic.Mcp.GenerateConfigTest do
  @moduledoc """
  Tests for the `mix prismatic.mcp.generate_config` task. Validates module
  surface and end-to-end stdout emission (avoids touching real files).
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Prismatic.Mcp.GenerateConfig

  describe "module surface" do
    test "Mix.Task is implemented" do
      assert Code.ensure_loaded?(GenerateConfig)
      assert function_exported?(GenerateConfig, :run, 1)
    end

    test "exposes a non-empty @shortdoc" do
      shortdoc = GenerateConfig.__info__(:attributes)[:shortdoc]
      assert is_list(shortdoc) and shortdoc != []
    end
  end

  describe "run/1 with --stdout" do
    test "emits a valid mcpServers JSON envelope for http mode" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          GenerateConfig.run([
            "--stdout",
            "--mode",
            "http",
            "--base-url",
            "http://127.0.0.1:4004"
          ])
        end)

      assert {:ok, decoded} = Jason.decode(output)
      assert is_map(decoded["mcpServers"])
      entry = decoded["mcpServers"]["prismatic-mcp"]
      assert is_map(entry)
      assert entry["transport"] == "http"
    end

    test "emits a valid mcpServers JSON envelope for stdio mode" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          GenerateConfig.run(["--stdout", "--mode", "stdio"])
        end)

      assert {:ok, decoded} = Jason.decode(output)
      entry = decoded["mcpServers"]["prismatic-mcp"]
      assert entry["command"] == "mix"
    end
  end
end
