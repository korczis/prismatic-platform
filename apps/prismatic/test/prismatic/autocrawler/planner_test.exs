defmodule Prismatic.Autocrawler.PlannerTest do
  @moduledoc """
  Smoke tests for Prismatic.Autocrawler.Planner.
  """

  use ExUnit.Case, async: true

  test "module loads successfully" do
    assert Code.ensure_loaded?(Prismatic.Autocrawler.Planner)
  end
end
