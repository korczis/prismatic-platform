defmodule Prismatic.MCP.ForbiddenPackagesTest do
  @moduledoc """
  Regression test: prevents reintroduction of npm package names that
  do not exist on the public registry. See `.claude/mcp.allowlist.json`
  for the canonical forbidden list and the rationale per package.

  These tests scan the on-disk MCP configuration AND the allowlist itself,
  so a typo in either file fails CI before it pollutes startup with
  npm E404 noise. The list of forbidden packages is the source of truth;
  individual scans use it directly rather than hardcoding strings here.
  """

  use ExUnit.Case, async: true

  @repo_root Path.expand("../../../../..", __DIR__)
  @config_path Path.join(@repo_root, ".claude/mcp-servers.json")
  @allowlist_path Path.join(@repo_root, ".claude/mcp.allowlist.json")

  defp read_json!(path) do
    path
    |> File.read!()
    |> Jason.decode!()
  end

  defp forbidden_packages do
    @allowlist_path
    |> read_json!()
    |> Map.fetch!("forbidden_packages")
  end

  defp stdio_servers(config) do
    config
    |> Map.fetch!("mcpServers")
    |> Enum.filter(fn {_name, spec} -> Map.get(spec, "type", "stdio") == "stdio" end)
  end

  defp args_packages(spec) do
    spec
    |> Map.get("args", [])
    |> Enum.reject(&(&1 == "-y" or String.starts_with?(&1, "/") or String.starts_with?(&1, "$")))
  end

  test ".claude/mcp-servers.json is present and parseable" do
    assert File.exists?(@config_path), "missing #{@config_path}"
    assert %{"mcpServers" => servers} = read_json!(@config_path)
    assert is_map(servers)
    assert map_size(servers) > 0
  end

  test ".claude/mcp.allowlist.json is present and contains a non-empty forbidden_packages list" do
    assert File.exists?(@allowlist_path), "missing #{@allowlist_path}"
    forbidden = forbidden_packages()
    assert is_list(forbidden)
    assert not Enum.empty?(forbidden)
  end

  test "no forbidden npm package appears anywhere in mcp-servers.json" do
    raw = File.read!(@config_path)

    leaks =
      Enum.filter(forbidden_packages(), fn pkg ->
        # Match the package as a quoted JSON string, anchored, so substrings
        # of legitimate names (none currently overlap, but defensive) cannot
        # produce a false positive.
        String.contains?(raw, "\"#{pkg}\"")
      end)

    assert leaks == [],
           """
           Forbidden MCP packages leaked into .claude/mcp-servers.json:

             #{Enum.join(leaks, "\n  ")}

           Remove these entries (and any matching env vars) or move them
           to .claude/mcp.allowlist.json under `servers` with status
           "remote" / "local" if they have a verified non-npm source.
           """
  end

  test "no stdio mcpServers entry's args[] contains a forbidden package" do
    config = read_json!(@config_path)
    forbidden = MapSet.new(forbidden_packages())

    bad =
      for {name, spec} <- stdio_servers(config),
          pkg <- args_packages(spec),
          MapSet.member?(forbidden, pkg) do
        "#{name} → #{pkg}"
      end

    assert bad == [],
           "Forbidden npm packages found in mcpServers args: #{Enum.join(bad, ", ")}"
  end

  test "skipIfMissingEnv only lists vars actually referenced by that server's env block" do
    # Looser invariant: when a server declares skipIfMissingEnv, every entry
    # must be referenced as a ${VAR} placeholder in its `env` block. Catches
    # typos like "GITLAP_TOKEN" or stale references after env-var renames.
    # Whether a var should *trigger* a skip is a per-server policy decision,
    # so we do not enforce that all env vars must appear in skipIfMissingEnv.
    config = read_json!(@config_path)

    bad =
      for {name, spec} <- stdio_servers(config),
          skip = Map.get(spec, "skipIfMissingEnv", []),
          skip != [],
          env_block = Map.get(spec, "env", %{}),
          env_keys = MapSet.new(Map.keys(env_block)),
          orphans = Enum.reject(skip, &MapSet.member?(env_keys, &1)),
          orphans != [] do
        {name, orphans}
      end

    assert bad == [],
           """
           skipIfMissingEnv references vars not declared in the server's env block:

             #{inspect(bad, pretty: true)}

           Either add the var to env (`"VAR": "${VAR}"`) or remove it from skipIfMissingEnv.
           """
  end

  test "documentation references in mcp-servers.json point to existing files" do
    config = read_json!(@config_path)
    docs = Map.get(config, "documentation", %{})

    pointers = [
      {"allowlist", Map.get(docs, "allowlist")},
      {"preflight", Map.get(docs, "preflight")},
      {"safe_startup", Map.get(docs, "safe_startup")}
    ]

    missing =
      pointers
      |> Enum.reject(fn {_, path} -> is_nil(path) end)
      |> Enum.filter(fn {_, path} -> not File.exists?(Path.join(@repo_root, path)) end)
      |> Enum.map(fn {key, path} -> "#{key}: #{path}" end)

    assert missing == [],
           "Broken documentation pointers in .claude/mcp-servers.json:\n  #{Enum.join(missing, "\n  ")}"
  end
end
