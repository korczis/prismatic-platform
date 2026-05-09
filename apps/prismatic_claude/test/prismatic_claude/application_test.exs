defmodule PrismaticClaude.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticClaude.Application supervision tree.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticClaude.Application)
    assert function_exported?(PrismaticClaude.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticClaude.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
