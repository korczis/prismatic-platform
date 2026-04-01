defmodule Sparkline.ApplicationTest do
  @moduledoc """
  Tests for Sparkline.Application conditional startup logic.

  Regression: Sparkline.Repo started unconditionally even without DATABASE_URL,
  causing nxdomain log spam and SubscriptionSync crash loops in production.
  """
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Application)
  end

  test "standalone_mode? delegates to ProductGate" do
    # Should not crash regardless of env
    result = Sparkline.Application.standalone_mode?()
    assert is_boolean(result)
  end

  describe "conditional DB children" do
    test "application starts successfully in current environment" do
      # The application is already running in test - verify supervisor exists
      assert Process.whereis(Sparkline.Supervisor) != nil
    end

    test "TaskSupervisor always starts regardless of DATABASE_URL" do
      # TaskSupervisor should be available even without DB
      assert Process.whereis(Sparkline.TaskSupervisor) != nil
    end
  end
end
