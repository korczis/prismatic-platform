defmodule PrismaticPowerGraph.OsintIngestionTest do
  @moduledoc """
  Smoke tests for PrismaticPowerGraph.OsintIngestion.

  Module now subscribes to consolidated Prismatic.PubSub registry.
  """

  use ExUnit.Case, async: true

  test "module loads successfully" do
    assert Code.ensure_loaded?(PrismaticPowerGraph.OsintIngestion)
  end

  test "exposes start_link/1 callback" do
    assert function_exported?(PrismaticPowerGraph.OsintIngestion, :start_link, 1)
  end
end
