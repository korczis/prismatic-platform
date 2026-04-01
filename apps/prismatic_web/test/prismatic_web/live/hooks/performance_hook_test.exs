defmodule PrismaticWeb.Live.Hooks.PerformanceHookTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Live.Hooks.PerformanceHook

  test "module is defined" do
    assert Code.ensure_loaded?(PerformanceHook)
  end

  test "on_mount callback exists" do
    assert function_exported?(PerformanceHook, :on_mount, 4)
  end
end
