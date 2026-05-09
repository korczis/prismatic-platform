defmodule PrismaticTranscendence.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticTranscendence.Application.

  Application is opt-in auto-start gated — boots a minimal empty
  supervisor unless `START_PRISMATIC_TRANSCENDENCE=true` env var or
  `config :prismatic_transcendence, :auto_start, true` is set.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticTranscendence.Application)
    assert function_exported?(PrismaticTranscendence.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticTranscendence.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
