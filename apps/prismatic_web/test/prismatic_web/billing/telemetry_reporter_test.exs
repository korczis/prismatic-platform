defmodule PrismaticWeb.Billing.TelemetryReporterTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Billing.TelemetryReporter)
  end
end
