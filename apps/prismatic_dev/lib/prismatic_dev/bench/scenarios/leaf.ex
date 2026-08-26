defmodule Prismatic.Dev.Bench.Scenarios.Leaf do
  @moduledoc """
  Scenario C — leaf module edit.

  Fixture: a no-op comment appended to
  `apps/prismatic_resilience/lib/prismatic_resilience.ex`. No other umbrella
  app depends on `prismatic_resilience` (verified by the design's grep over
  `apps/*/mix.exs`), so exactly one module recompiles.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @fixture "apps/prismatic_resilience/lib/prismatic_resilience.ex"

  @impl true
  def name, do: "C"

  @impl true
  def description, do: "leaf module edit: only PrismaticResilience recompiles"

  @impl true
  def fixture_path, do: @fixture

  @impl true
  def expectation, do: "modules_compiled == 1"

  @impl true
  def setup(%Context{} = ctx), do: Edit.setup(ctx, name(), @fixture)

  @impl true
  def run(%Context{} = ctx), do: Edit.run_compile(ctx)

  @impl true
  def assert(_ctx, phases), do: Edit.assert_compile(phases, &(&1 == 1), "== 1")

  @impl true
  def cleanup(%Context{} = ctx), do: Edit.cleanup(ctx)
end
