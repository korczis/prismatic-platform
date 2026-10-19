defmodule Prismatic.Dev.Bench.Scenarios.WarmNoop do
  @moduledoc """
  Scenario B — warm no-op compile.

  Precondition: a dev build already exists under `MIX_BUILD_ROOT` (restored or
  previously compiled). Measured step: `mix compile --verbose` at the repo
  root. Assertion: zero modules compiled — the P0 gate G1 of the design. No
  fixture is edited.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @impl true
  def name, do: "B"

  @impl true
  def description, do: "warm worktree: no-op compile on an existing build"

  @impl true
  def fixture_path, do: nil

  @impl true
  def expectation, do: "modules_compiled == 0"

  @impl true
  def setup(%Context{} = ctx), do: {:ok, Context.note(ctx, "no fixture (no-op scenario)")}

  @impl true
  def run(%Context{} = ctx), do: Edit.run_compile(ctx)

  @impl true
  def assert(_ctx, phases), do: Edit.assert_compile(phases, &(&1 == 0), "== 0")

  @impl true
  def cleanup(_ctx), do: :ok
end
