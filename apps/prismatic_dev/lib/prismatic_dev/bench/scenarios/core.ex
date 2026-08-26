defmodule Prismatic.Dev.Bench.Scenarios.Core do
  @moduledoc """
  Scenario D — core module edit.

  Fixture: a no-op comment appended to `apps/prismatic_web/lib/prismatic_web.ex`.
  Every `use PrismaticWeb, ...` site (658 counted by the design) is a
  compile-time dependent, so the recompile cone is at least that large. The
  threshold is the design's prediction; a smaller observed count is reported
  as a finding, not silently accepted.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @fixture "apps/prismatic_web/lib/prismatic_web.ex"
  @min_dependents 658

  @impl true
  def name, do: "D"

  @impl true
  def description, do: "core module edit: PrismaticWeb and its compile-time dependents"

  @impl true
  def fixture_path, do: @fixture

  @impl true
  def expectation, do: "modules_compiled >= #{@min_dependents}"

  @doc "The design's predicted lower bound of compile-time dependents."
  @spec min_dependents() :: pos_integer()
  def min_dependents, do: @min_dependents

  @impl true
  def setup(%Context{} = ctx), do: Edit.setup(ctx, name(), @fixture)

  @impl true
  def run(%Context{} = ctx), do: Edit.run_compile(ctx)

  @impl true
  def assert(_ctx, phases),
    do: Edit.assert_compile(phases, &(&1 >= @min_dependents), ">= #{@min_dependents}")

  @impl true
  def cleanup(%Context{} = ctx), do: Edit.cleanup(ctx)
end
