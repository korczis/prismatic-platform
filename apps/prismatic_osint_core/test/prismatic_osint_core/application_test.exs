defmodule PrismaticOsintCore.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticOsintCore.Application.

  Application is opt-in auto-start gated — boots a minimal empty
  supervisor unless `START_PRISMATIC_OSINT_CORE=true` env var or
  `config :prismatic_osint_core, :auto_start, true` is set.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticOsintCore.Application)
    assert function_exported?(PrismaticOsintCore.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticOsintCore.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
