defmodule Prismatic.MCP.ServerManagerSkipTest do
  @moduledoc """
  Regression tests for `Prismatic.MCP.ServerManager.missing_required_envs/1`
  and the stdio start path's `skipIfMissingEnv` short-circuit.

  Background: prior to commit `c577fd9d0a`, the `skipIfMissingEnv` field in
  `.claude/mcp-servers.json` was a Prismatic-specific extension consumed only
  by `scripts/mcp/preflight.sh`. The runtime supervisor (`ServerManager`)
  ignored it and would still invoke `npx` for env-gated servers, producing
  npm E404 / auth-failure noise. The follow-up commit threads the field
  through `start_stdio_server/2` so missing-env servers SKIP cleanly at
  boot, without ever calling `System.find_executable/1` or `Port.open/2`.

  These tests pin that contract.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.ServerManager

  @uniq_var "PRISMATIC_MCP_SKIP_PROBE_#{:erlang.unique_integer([:positive])}"

  describe "missing_required_envs/1" do
    test "returns [] when skipIfMissingEnv is absent" do
      assert ServerManager.missing_required_envs(%{}) == []
    end

    test "returns [] when skipIfMissingEnv is empty list" do
      assert ServerManager.missing_required_envs(%{"skipIfMissingEnv" => []}) == []
    end

    test "returns the var when System.get_env is nil" do
      System.delete_env(@uniq_var)

      assert ServerManager.missing_required_envs(%{"skipIfMissingEnv" => [@uniq_var]}) == [
               @uniq_var
             ]
    end

    test "returns the var when System.get_env is empty string" do
      System.put_env(@uniq_var, "")

      try do
        assert ServerManager.missing_required_envs(%{"skipIfMissingEnv" => [@uniq_var]}) == [
                 @uniq_var
               ]
      after
        System.delete_env(@uniq_var)
      end
    end

    test "returns [] when env var has a non-empty value" do
      System.put_env(@uniq_var, "present")

      try do
        assert ServerManager.missing_required_envs(%{"skipIfMissingEnv" => [@uniq_var]}) == []
      after
        System.delete_env(@uniq_var)
      end
    end

    test "returns only the missing subset for multi-var configs" do
      set_var = "#{@uniq_var}_SET"
      unset_var = "#{@uniq_var}_UNSET"

      System.put_env(set_var, "x")
      System.delete_env(unset_var)

      try do
        assert ServerManager.missing_required_envs(%{
                 "skipIfMissingEnv" => [set_var, unset_var]
               }) == [unset_var]
      after
        System.delete_env(set_var)
      end
    end

    test "is defensive against non-map input" do
      assert ServerManager.missing_required_envs(nil) == []
      assert ServerManager.missing_required_envs("not a map") == []
      assert ServerManager.missing_required_envs([]) == []
    end
  end

  describe ".claude/mcp-servers.json contract" do
    @repo_root Path.expand("../../../../..", __DIR__)

    setup do
      config_path = Path.join(@repo_root, ".claude/mcp-servers.json")
      config = config_path |> File.read!() |> Jason.decode!()
      {:ok, config: config}
    end

    test "every server with optional env vars declares skipIfMissingEnv (or has none)", %{
      config: config
    } do
      # Servers that require ANY env var the platform has marked as `optional`
      # should also declare skipIfMissingEnv so ServerManager honors it. This
      # test makes the link between env-block + skipIfMissingEnv explicit so
      # adding an env-gated server without a skip-clause is caught at CI time.
      optional = MapSet.new(get_in(config, ["environment", "optional"]) || [])

      offenders =
        for {name, spec} <- Map.fetch!(config, "mcpServers"),
            Map.get(spec, "type", "stdio") == "stdio",
            Map.get(spec, "enabled", true) == true,
            env_block = Map.get(spec, "env", %{}),
            map_size(env_block) > 0,
            declared = MapSet.new(Map.get(spec, "skipIfMissingEnv", [])),
            unguarded =
              Enum.filter(Map.keys(env_block), fn k ->
                MapSet.member?(optional, k) and not MapSet.member?(declared, k)
              end),
            unguarded != [] do
          {name, unguarded}
        end

      # Some servers declare optional vars that they can run *without* (e.g.
      # context7's CONTEXT7_API_KEY enables higher rate limits but isn't
      # required). Those are acceptable opt-ins, but the list must be small
      # and explicit. We allow at most a known set of intentionally-unguarded
      # servers; anything else fails the regression so it gets reviewed.
      known_unguarded = MapSet.new(["context7", "flowbite", "gitlab"])

      surprise =
        offenders
        |> Enum.reject(fn {name, _} -> MapSet.member?(known_unguarded, name) end)

      assert surprise == [],
             """
             New env-gated stdio server(s) without skipIfMissingEnv:

               #{inspect(surprise, pretty: true)}

             Either add a `"skipIfMissingEnv": [...]` clause so ServerManager
             can skip the server when env is absent, or extend
             `known_unguarded` in this test with rationale.
             """
    end

    test "filesystem capabilities are stable (catches silent renames)", %{config: config} do
      caps = get_in(config, ["mcpServers", "filesystem", "capabilities"])
      # Pinned canonical capability strings. Renaming requires a deliberate
      # update here AND a sweep of any consumer that pattern-matches on
      # capability values (none in-tree at the time of writing, but the
      # snapshot prevents future silent drift).
      assert caps == [
               "file_operations",
               "directory_traversal",
               "file_search",
               "file_watching"
             ]
    end
  end
end
