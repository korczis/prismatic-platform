defmodule PrismaticTelemetry.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticTelemetry.Application after the :console formatter
  override removal.

  Ensures the Application module is loaded and the supervisor is running.
  Logger formatter setup now lives in `config/config.exs` via
  `Prismatic.Observability.format/4`; this app no longer reconfigures the
  :console backend.
  """
  use ExUnit.Case, async: true

  test "Application module is loaded" do
    assert Code.ensure_loaded?(PrismaticTelemetry.Application)
  end

  test "supervisor is running" do
    pid = Process.whereis(PrismaticTelemetry.Supervisor)
    assert pid != nil
    assert Process.alive?(pid)
  end
end
