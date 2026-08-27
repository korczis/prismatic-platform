defmodule Prismatic.Dev.Bench.Scenarios.Heex do
  @moduledoc """
  Scenario F — HEEx template edit.

  Fixture: an HTML comment appended to
  `apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex`,
  embedded by `PrismaticWeb.Layouts` through `embed_templates` and tracked
  as an `@external_resource`. Expected: exactly one module recompiles. A
  higher count means some module has a compile-time dependency on `Layouts`
  — that list is the finding; the assertion is not loosened.
  """

  @behaviour Prismatic.Dev.Bench.Scenario

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenarios.Edit

  @fixture "apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex"

  @impl true
  def name, do: "F"

  @impl true
  def description, do: "HEEx layout edit: only PrismaticWeb.Layouts recompiles"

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
