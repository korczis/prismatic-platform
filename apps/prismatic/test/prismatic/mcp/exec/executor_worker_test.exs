defmodule Prismatic.MCP.Exec.ExecutorWorkerTest do
  @moduledoc """
  Smoke tests for Prismatic.MCP.Exec.ExecutorWorker.

  Worker now has typed rescue at native boundaries — see commit body
  for the death-spiral pattern this prevents (DBConnection.ConnectionError
  in pool exhaustion).
  """

  use ExUnit.Case, async: true

  test "module loads successfully" do
    assert Code.ensure_loaded?(Prismatic.MCP.Exec.ExecutorWorker)
  end

  test "exposes start_link/1 callback" do
    assert function_exported?(Prismatic.MCP.Exec.ExecutorWorker, :start_link, 1)
  end
end
