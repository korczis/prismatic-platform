defmodule Prismatic.Dev.Bench.Scenarios.RuntimeConfig do
  @moduledoc """
  Scenario J — runtime-only config edit.

  Fixture: a no-op comment appended to `config/runtime.exs`. The file is
  outside the compile-time config closure
  (`Prismatic.Dev.Fingerprint.compile_config/2` excludes it), so nothing may
  recompile: `modules_compiled == 0`.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @fixture "config/runtime.exs"

  @impl true
  def name, do: "J"

  @impl true
  def description, do: "runtime-only config edit: zero modules recompiled"

  @impl true
  def fixture_path, do: @fixture

  @impl true
  def expectation, do: "modules_compiled == 0"

  @impl true
  def setup(%Context{} = ctx), do: Edit.setup(ctx, name(), @fixture)

  @impl true
  def run(%Context{} = ctx), do: Edit.run_compile(ctx)

  @impl true
  def assert(_ctx, phases), do: Edit.assert_compile(phases, &(&1 == 0), "== 0")

  @impl true
  def cleanup(%Context{} = ctx), do: Edit.cleanup(ctx)
end
