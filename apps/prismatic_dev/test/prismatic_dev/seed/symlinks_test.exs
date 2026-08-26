defmodule Prismatic.Dev.Seed.SymlinksTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Seed.Symlinks

  @moduletag :tmp_dir

  # Old geometry: worktree /x/repo, build at /x/repo/_build/dev.
  @old_root "/x/repo"
  @old_build "/x/repo/_build/dev"

  defp link_target(link) do
    {:ok, t} = :file.read_link_all(String.to_charlist(link))
    List.to_string(t)
  end

  defp stage!(tmp) do
    stage = Path.join(tmp, "stage")
    File.mkdir_p!(Path.join([stage, "lib", "app", "ebin"]))
    File.mkdir_p!(Path.join([stage, "lib", "dep", "ebin"]))
    File.write!(Path.join([stage, "lib", "app", "ebin", "a.beam"]), "a")
    # escapes: lib/app/priv -> ../../../../apps/app/priv  (= /x/repo/apps/app/priv)
    File.ln_s!("../../../../apps/app/priv", Path.join([stage, "lib", "app", "priv"]))
    # escapes, absolute, outside the worktree entirely
    File.ln_s!("/opt/shared/include", Path.join([stage, "lib", "dep", "include"]))
    # internal: lib/dep/src -> ../app/ebin (stays inside the build)
    File.ln_s!("../app/ebin", Path.join([stage, "lib", "dep", "src"]))
    stage
  end

  test "detach removes escaping links, keeps internal ones, records the sidecar", %{tmp_dir: tmp} do
    stage = stage!(tmp)

    assert {:ok, 2} = Symlinks.detach(stage, @old_build)
    refute File.exists?(Path.join([stage, "lib", "app", "priv"]))
    refute File.exists?(Path.join([stage, "lib", "dep", "include"]))
    assert link_target(Path.join([stage, "lib", "dep", "src"])) == "../app/ebin"

    assert {:ok, entries} = Symlinks.read_sidecar(stage)

    assert entries == [
             %{path: "lib/app/priv", target: "../../../../apps/app/priv"},
             %{path: "lib/dep/include", target: "/opt/shared/include"}
           ]
  end

  test "reattach recreates the links re-rooted, relative stays relative", %{tmp_dir: tmp} do
    stage = stage!(tmp)
    {:ok, 2} = Symlinks.detach(stage, @old_build)
    new_root = Path.join(tmp, "wt")

    assert {:ok, 2} = Symlinks.reattach(stage, @old_root, new_root, @old_build)

    priv = Path.join([stage, "lib", "app", "priv"])
    refute String.starts_with?(link_target(priv), "/")

    assert Path.expand(link_target(priv), Path.dirname(priv)) ==
             Path.join([new_root, "apps", "app", "priv"])

    # outside the old worktree: unchanged
    assert link_target(Path.join([stage, "lib", "dep", "include"])) == "/opt/shared/include"
    # reattach is idempotent
    assert {:ok, 2} = Symlinks.reattach(stage, @old_root, new_root, @old_build)
  end

  test "a build without a sidecar reattaches nothing", %{tmp_dir: tmp} do
    File.mkdir_p!(Path.join(tmp, "b"))
    assert {:ok, 0} = Symlinks.reattach(Path.join(tmp, "b"), @old_root, "/y", @old_build)
  end

  test "a sidecar naming a path outside the build is refused", %{tmp_dir: tmp} do
    build = Path.join(tmp, "b")
    File.mkdir_p!(Path.join(build, ".prismatic-seed"))

    File.write!(
      Path.join([build, ".prismatic-seed", "symlinks.json"]),
      JSON.encode!([%{path: "../escape", target: "/etc"}])
    )

    assert {:error, {:reattach, "../escape", _}} =
             Symlinks.reattach(build, @old_root, "/y", @old_build)

    refute File.exists?(Path.join(tmp, "escape"))
  end

  test "a malformed sidecar is an error, not a silent skip", %{tmp_dir: tmp} do
    build = Path.join(tmp, "b")
    File.mkdir_p!(Path.join(build, ".prismatic-seed"))
    File.write!(Path.join([build, ".prismatic-seed", "symlinks.json"]), "[1]")
    assert {:error, {:sidecar_invalid, 1}} = Symlinks.read_sidecar(build)
  end
end
