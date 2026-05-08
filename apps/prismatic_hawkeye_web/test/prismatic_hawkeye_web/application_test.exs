defmodule PrismaticHawkeyeWeb.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticHawkeyeWeb.Application opt-in auto-start gating.

  Verifies the Application module is loaded and (when auto_start is enabled
  in the test env via config/test.auto_start.exs) the named supervisor is
  running.
  """
  use ExUnit.Case, async: true

  test "Application module is loaded" do
    assert Code.ensure_loaded?(PrismaticHawkeyeWeb.Application)
  end

  test "supervisor is running when auto_start is enabled in test env" do
    if Application.get_env(:prismatic_hawkeye_web, :auto_start, false) do
      pid = Process.whereis(PrismaticHawkeyeWeb.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end
end
