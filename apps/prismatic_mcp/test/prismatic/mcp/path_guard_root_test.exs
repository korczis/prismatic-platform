defmodule Prismatic.MCP.PathGuardRootTest do
  @moduledoc """
  Regression test for the umbrella root under the worktree env (#2089 review).

  `PathGuard.project_root/0` used `Path.dirname(Path.dirname(Mix.Project.build_path()))`.
  `Mix.Project.build_path/0` returns `MIX_BUILD_PATH` verbatim, and `wt env --export` sets it
  to `<primary>/tmp/worktrees/<id>/_build`, so the root became `<primary>/tmp/worktrees`.
  ServerManager, AutoBootOrchestrator and the DevTools TestRunner then read no config and
  listed no apps, silently.
  """

  # Why async: false: the test sets MIX_BUILD_PATH for the whole VM.
  use ExUnit.Case, async: false

  alias Prismatic.MCP.PathGuard

  # This file lives at <checkout>/apps/prismatic_mcp/test/prismatic/mcp/.
  @checkout Path.expand("../../../../..", __DIR__)

  setup do
    saved_build_path = System.get_env("MIX_BUILD_PATH")
    saved_config = Application.fetch_env(:prismatic_mcp, :path_guard)
    Application.delete_env(:prismatic_mcp, :path_guard)
    # The root is cached per VM (#2126); resolve it afresh under this test's environment.
    PathGuard.reset_project_root()

    on_exit(fn ->
      PathGuard.reset_project_root()

      if saved_build_path,
        do: System.put_env("MIX_BUILD_PATH", saved_build_path),
        else: System.delete_env("MIX_BUILD_PATH")

      case saved_config do
        {:ok, value} -> Application.put_env(:prismatic_mcp, :path_guard, value)
        :error -> Application.delete_env(:prismatic_mcp, :path_guard)
      end
    end)

    :ok
  end

  test "the root is the checkout when MIX_BUILD_PATH points outside it" do
    outside =
      Path.join([
        System.tmp_dir!(),
        "path-guard-root-#{System.unique_integer([:positive])}",
        "tmp",
        "worktrees",
        "some-worktree",
        "_build"
      ])

    System.put_env("MIX_BUILD_PATH", outside)

    assert PathGuard.project_root() == @checkout

    assert File.regular?(
             Path.join([PathGuard.project_root(), "apps", "prismatic_mcp", "mix.exs"])
           )
  end

  test "a configured :project_root still wins" do
    Application.put_env(:prismatic_mcp, :path_guard, %{project_root: "/configured/root"})

    assert PathGuard.project_root() == "/configured/root"
  end
end
