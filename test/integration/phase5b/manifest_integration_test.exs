Code.require_file("test_helper.exs", __DIR__)

defmodule Phase5B.ManifestIntegrationTest do
  @moduledoc """
  Integration test for `.aiad/manifest.toml`.

  Scenario 5/5: Manifest correctness. The manifest is the canonical
  declaration of project metadata, autoload priority, adapters, and
  policy paths. It must parse cleanly, declare all required top-level
  tables, and the policy file paths it references must exist on disk.

  TACH: parses the real `.aiad/manifest.toml` (no mock) AND a fixture
  manifest to cover the structural contract independently of evolving
  entity counts.
  """
  use ExUnit.Case, async: false

  alias Phase5B.TestHelper

  @real_manifest Path.join([TestHelper.repo_root(), ".aiad", "manifest.toml"])
  @fixture_manifest TestHelper.fixture_manifest()
  @required_top_level_keys ~w(project autoload adapters policies)

  defp parse_toml_minimal(path) do
    # Lightweight TOML reader: returns a flat map of "table.key" => string|int|bool|list,
    # plus a `tables` MapSet for table-presence checks. Sufficient for structural assertions.
    raw = File.read!(path)

    {tables, kv, _current} =
      raw
      |> String.split(~r/\r?\n/, trim: false)
      |> Enum.reduce({MapSet.new(), %{}, nil}, fn line, {tables, kv, current} ->
        cond do
          line =~ ~r/^\s*#/ or String.trim(line) == "" ->
            {tables, kv, current}

          match = Regex.run(~r/^\s*\[([^\]]+)\]\s*$/, line) ->
            [_, table] = match
            {MapSet.put(tables, table), kv, table}

          match = Regex.run(~r/^\s*([A-Za-z0-9_]+)\s*=\s*(.+?)\s*$/, line) ->
            [_, key, val] = match
            full_key = if current, do: "#{current}.#{key}", else: key
            {tables, Map.put(kv, full_key, decode(val)), current}

          true ->
            {tables, kv, current}
        end
      end)

    %{tables: tables, kv: kv}
  end

  defp decode(<<?", _::binary>> = s), do: String.trim(s, "\"")
  defp decode("true"), do: true
  defp decode("false"), do: false
  defp decode(s) do
    case Integer.parse(s) do
      {n, ""} -> n
      _ -> s
    end
  end

  test "real .aiad/manifest.toml exists and parses" do
    assert File.exists?(@real_manifest), "Phase 5B requires .aiad/manifest.toml"
    parsed = parse_toml_minimal(@real_manifest)
    refute Enum.empty?(parsed.tables)
    refute Enum.empty?(parsed.kv)
  end

  test "real manifest declares all required top-level tables" do
    parsed = parse_toml_minimal(@real_manifest)
    for table <- @required_top_level_keys do
      assert MapSet.member?(parsed.tables, table),
             "manifest must declare [#{table}] (got: #{inspect(MapSet.to_list(parsed.tables))})"
    end
  end

  test "real manifest project.name and project.version are present" do
    parsed = parse_toml_minimal(@real_manifest)
    assert is_binary(parsed.kv["project.name"])
    assert is_binary(parsed.kv["project.version"])
    assert parsed.kv["project.version"] =~ ~r/^\d+\.\d+\.\d+/, "semver expected"
  end

  test "real manifest policy paths resolve to existing files" do
    parsed = parse_toml_minimal(@real_manifest)
    aiad_root = Path.dirname(@real_manifest)

    policy_paths =
      parsed.kv
      |> Enum.filter(fn {k, v} -> String.starts_with?(k, "policies.") and is_binary(v) and String.ends_with?(v, ".md") end)
      |> Enum.map(fn {_k, rel} -> Path.join(aiad_root, rel) end)

    refute Enum.empty?(policy_paths), "manifest should declare at least one policy file"
    for p <- policy_paths,
        do: assert(File.exists?(p), "manifest policy path missing on disk: #{p}")
  end

  test "fixture manifest matches structural contract independently of entity counts" do
    assert File.exists?(@fixture_manifest)
    parsed = parse_toml_minimal(@fixture_manifest)

    for table <- @required_top_level_keys,
        do: assert(MapSet.member?(parsed.tables, table), "fixture missing [#{table}]")

    assert parsed.kv["project.name"] == "Phase 5B Fixture Project"
    assert parsed.kv["autoload.enabled"] == true
    assert parsed.kv["policies.allow_bidirectional"] == false
  end
end
