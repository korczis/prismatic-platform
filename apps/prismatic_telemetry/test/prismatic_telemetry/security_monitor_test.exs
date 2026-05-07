defmodule PrismaticTelemetry.SecurityMonitorTest do
  @moduledoc """
  Smoke tests for the PrismaticTelemetry SecurityMonitor.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests for the
  compliance score calculation and detection severity determination.
  """
  use ExUnit.Case, async: true

  alias PrismaticTelemetry.SecurityMonitor

  test "module is loaded" do
    assert Code.ensure_loaded?(SecurityMonitor)
  end

  test "exports public functions" do
    functions = SecurityMonitor.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
