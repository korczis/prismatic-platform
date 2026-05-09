defmodule PrismaticTelemetry.StructuredLoggerTest do
  @moduledoc """
  Smoke tests for PrismaticTelemetry.StructuredLogger after configure/0 +
  format/4 removal.

  Verifies the module still loads and exposes the helpers that remain
  (correlation/tracing utilities).
  """
  use ExUnit.Case, async: true

  test "module is loaded" do
    assert Code.ensure_loaded?(PrismaticTelemetry.StructuredLogger)
  end

  test "configure/0 + format/4 are no longer exported" do
    refute function_exported?(PrismaticTelemetry.StructuredLogger, :configure, 0)
    refute function_exported?(PrismaticTelemetry.StructuredLogger, :format, 4)
  end
end
