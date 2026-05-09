defmodule PrismaticPresales.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticPresales.Application.

  Application is opt-in auto-start gated — boots a minimal empty
  supervisor unless `START_PRISMATIC_PRESALES=true` env var or
  `config :prismatic_presales, :auto_start, true` is set.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticPresales.Application)
    assert function_exported?(PrismaticPresales.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticPresales.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
