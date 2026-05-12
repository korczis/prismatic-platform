defmodule Prismatic.MCP.ConfigGeneratorTest do
  @moduledoc """
  Tests for `Prismatic.MCP.ConfigGenerator` — the shared module that both
  `PrismaticApi.Controllers.McpController.mcp_json/2` and the
  `mix prismatic.mcp.generate_config` task rely on.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.ConfigGenerator

  describe "build/1 — stdio mode" do
    test "emits stdio transport descriptor with default service name" do
      config = ConfigGenerator.build(mode: :stdio, cwd: "/tmp/example")

      entry = config["mcpServers"]["prismatic-mcp"]
      assert entry["transport"] == "stdio"
      assert entry["command"] == "mix"
      assert entry["args"] == ["mcp.stdio"]
      assert entry["cwd"] == "/tmp/example"
      assert entry["profile"] == "read_only"
    end

    test "merges env map when non-empty" do
      config = ConfigGenerator.build(mode: :stdio, cwd: "/tmp", env: %{"FOO" => "bar"})
      assert config["mcpServers"]["prismatic-mcp"]["env"] == %{"FOO" => "bar"}
    end

    test "omits env key when env is empty" do
      config = ConfigGenerator.build(mode: :stdio, cwd: "/tmp", env: %{})
      refute Map.has_key?(config["mcpServers"]["prismatic-mcp"], "env")
    end
  end

  describe "build/1 — http mode" do
    test "emits http transport with baseUrl + endpoint catalog" do
      config = ConfigGenerator.build(mode: :http, base_url: "http://127.0.0.1:4004")

      entry = config["mcpServers"]["prismatic-mcp"]
      assert entry["transport"] == "http"
      assert entry["baseUrl"] == "http://127.0.0.1:4004"
      assert entry["endpoints"]["jsonrpc"] == "/api/mcp/jsonrpc"
      assert entry["endpoints"]["describe"] == "/api/mcp/describe"
      refute Map.has_key?(entry, "auth")
    end

    test "includes auth block when token is provided" do
      config =
        ConfigGenerator.build(
          mode: :http,
          base_url: "http://127.0.0.1:4004",
          token: "abc-secret"
        )

      auth = config["mcpServers"]["prismatic-mcp"]["auth"]
      assert auth["type"] == "bearer"
      assert auth["header"] == "Authorization"
      assert auth["token"] == "abc-secret"
    end

    test "omits auth block for empty token" do
      config = ConfigGenerator.build(mode: :http, token: "")
      refute Map.has_key?(config["mcpServers"]["prismatic-mcp"], "auth")
    end
  end

  describe "build/1 — profile and service name" do
    test "normalizes invalid profile to read_only" do
      config = ConfigGenerator.build(mode: :stdio, cwd: "/tmp", profile: "nonsense")
      assert config["mcpServers"]["prismatic-mcp"]["profile"] == "read_only"
    end

    test "respects full_access profile" do
      config = ConfigGenerator.build(mode: :http, profile: "full_access")
      assert config["mcpServers"]["prismatic-mcp"]["profile"] == "full_access"
    end

    test "respects custom service name" do
      config = ConfigGenerator.build(mode: :http, service_name: "my-custom-mcp")
      assert Map.has_key?(config["mcpServers"], "my-custom-mcp")
    end
  end

  describe "to_json/1" do
    test "serializes to pretty JSON" do
      config = ConfigGenerator.build(mode: :http)
      {:ok, iodata} = ConfigGenerator.to_json(config)
      json = IO.iodata_to_binary(iodata)

      assert {:ok, decoded} = Jason.decode(json)
      assert decoded["mcpServers"]["prismatic-mcp"]["transport"] == "http"
      # Pretty-printed should contain newlines
      assert String.contains?(json, "\n")
    end
  end

  describe "write/3 — backup behavior" do
    setup do
      tmp = Path.join(System.tmp_dir!(), "mcp-gen-test-#{System.unique_integer([:positive])}")
      File.mkdir_p!(tmp)
      target = Path.join(tmp, ".mcp.json")

      on_exit(fn ->
        File.rm_rf!(tmp)
      end)

      {:ok, %{tmp: tmp, target: target}}
    end

    test "writes new file with backup=nil when target does not exist", %{target: target} do
      config = ConfigGenerator.build(mode: :http)
      {:ok, %{path: ^target, backup: nil}} = ConfigGenerator.write(config, target, false)
      assert File.exists?(target)
    end

    test "backs up existing file when force?=false", %{target: target} do
      File.write!(target, ~s({"existing": "content"}))

      config = ConfigGenerator.build(mode: :http)
      {:ok, %{path: ^target, backup: backup_path}} = ConfigGenerator.write(config, target, false)

      assert backup_path != nil
      assert String.starts_with?(backup_path, target <> ".bak.")
      assert File.exists?(backup_path)
      assert File.read!(backup_path) == ~s({"existing": "content"})
    end

    test "overwrites without backup when force?=true", %{target: target} do
      File.write!(target, ~s({"existing": "content"}))

      config = ConfigGenerator.build(mode: :http)
      {:ok, %{path: ^target, backup: nil}} = ConfigGenerator.write(config, target, true)

      # No backup files should exist
      dir = Path.dirname(target)
      backups = File.ls!(dir) |> Enum.filter(&String.contains?(&1, ".bak."))
      assert backups == []
    end
  end
end
