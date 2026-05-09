defmodule PrismaticVisitorIntelligence.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticVisitorIntelligence.Application.

  Application is opt-in auto-start gated — boots a minimal empty
  supervisor unless `START_PRISMATIC_VISITOR_INTELLIGENCE=true` env var or
  `config :prismatic_visitor_intelligence, :auto_start, true` is set.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticVisitorIntelligence.Application)
    assert function_exported?(PrismaticVisitorIntelligence.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticVisitorIntelligence.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
