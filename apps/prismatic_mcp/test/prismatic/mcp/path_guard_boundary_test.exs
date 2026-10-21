defmodule Prismatic.MCP.PathGuardBoundaryTest do
  @moduledoc """
  Regression (#2169): `validate_project_boundary/2` used `String.starts_with?/2` without a
  separator, so a sibling directory whose name begins with the root's name (`/root-evil`
  for a `/root` boundary) counted as inside the project.

  `async: false` because the tests replace the `:path_guard` application environment.
  """
  use ExUnit.Case, async: false

  alias Prismatic.MCP.PathGuard

  setup do
    saved_config = Application.fetch_env(:prismatic_mcp, :path_guard)

    base =
      Path.join(System.tmp_dir!(), "path-guard-boundary-#{System.unique_integer([:positive])}")

    root = Path.join(base, "root")
    sibling = Path.join(base, "root-evil")
    File.mkdir_p!(root)
    File.mkdir_p!(sibling)
    File.write!(Path.join(root, "mix.exs"), "")
    File.write!(Path.join(sibling, "mix.exs"), "")

    Application.put_env(:prismatic_mcp, :path_guard, %{project_root: root})

    on_exit(fn ->
      File.rm_rf!(base)

      case saved_config do
        {:ok, value} -> Application.put_env(:prismatic_mcp, :path_guard, value)
        :error -> Application.delete_env(:prismatic_mcp, :path_guard)
      end
    end)

    %{root: root, sibling: sibling}
  end

  test "a sibling whose name starts with the root's name is outside", %{sibling: sibling} do
    evil = Path.join(sibling, "mix.exs")

    refute PathGuard.within_project?(evil)
    refute PathGuard.within_project?(sibling)

    assert {:error, "Path outside project boundary: " <> ^evil} =
             PathGuard.validate_read_path(evil)

    assert {:error, "Path outside project boundary: " <> ^evil} =
             PathGuard.validate_write_path(evil)
  end

  test "a relative path that climbs into the sibling is outside", %{sibling: sibling} do
    assert {:error, "Path outside project boundary: " <> path} =
             PathGuard.validate_read_path("../root-evil/mix.exs")

    assert path == Path.join(sibling, "mix.exs")
  end

  test "positive control: the root and paths below it are inside", %{root: root} do
    assert PathGuard.within_project?(root)
    assert PathGuard.within_project?(Path.join(root, "mix.exs"))
    assert PathGuard.within_project?(Path.join([root, "apps", "a", "lib", "a.ex"]))
    assert {:ok, _path} = PathGuard.validate_read_path("mix.exs")
  end
end
