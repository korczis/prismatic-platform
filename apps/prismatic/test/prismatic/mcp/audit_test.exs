defmodule Prismatic.MCP.AuditTest do
  @moduledoc """
  TACH structural mirror — Audit module exposes log_exec_request/2,
  log_exec_success/2, log_exec_error/2, log_exec_exception/2 with
  ETS-backed in-memory persistence and telemetry emission.
  """

  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(Prismatic.MCP.Audit)
  end
end
