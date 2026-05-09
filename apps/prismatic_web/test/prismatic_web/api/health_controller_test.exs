defmodule PrismaticWeb.Api.HealthControllerTest do
  @moduledoc """
  Smoke tests for PrismaticWeb.Api.HealthController.

  Health endpoint is the platform's primary uptime probe (200 OK from
  /api/v1/health under <10ms p50 budget). The B5 commit added defensive
  nil-handling for cold-boot states.
  """

  use ExUnit.Case, async: true

  test "controller module loads successfully" do
    assert Code.ensure_loaded?(PrismaticWeb.Api.HealthController)
  end

  test "controller exposes /api/v1/health action" do
    assert function_exported?(PrismaticWeb.Api.HealthController, :index, 2)
  end
end
