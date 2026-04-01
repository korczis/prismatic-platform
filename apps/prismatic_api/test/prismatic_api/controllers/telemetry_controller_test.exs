defmodule PrismaticApi.Controllers.TelemetryControllerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Controllers.TelemetryController)
  end
end
