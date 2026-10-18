defmodule Prismatic.MCP.McpServersConfigContractTest do
  @moduledoc """
  Contract between the checked-in MCP server configs and the self-spawn guards.

  `.claude/mcp-servers.json` describes `prismatic-mcp-stdio` (`mix mcp.stdio`) for MCP
  clients. If that entry ever became autoloadable, AutoBootOrchestrator would launch the
  umbrella from inside itself — the 2026-10-06 runaway process tree. ServerManager refuses
  such a spawn at runtime anyway; this test fails the change that reintroduces it in config.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.{AutoBootOrchestrator, ServerManager}

  @repo_root Path.expand("../../../../..", __DIR__)

  test "no autoloadable server in .claude/mcp-servers.json boots this umbrella's MCP task" do
    servers = read_servers!(".claude/mcp-servers.json")

    offenders =
      for {name, config} <- servers,
          ServerManager.self_spawn?(config),
          AutoBootOrchestrator.autoloadable?(config),
          do: name

    assert offenders == [],
           "set \"autoLoad\": false on #{inspect(offenders)} — AutoBootOrchestrator would " <>
             "spawn the umbrella's own MCP server recursively"
  end

  test "positive control: the detector recognises the real stdio entries" do
    assert ServerManager.self_spawn?(read_servers!(".mcp.json")["prismatic"])

    assert ServerManager.self_spawn?(
             read_servers!(".claude/mcp-servers.json")["prismatic-mcp-stdio"]
           )
  end

  defp read_servers!(relative) do
    @repo_root
    |> Path.join(relative)
    |> File.read!()
    |> Jason.decode!()
    |> Map.fetch!("mcpServers")
  end
end
