defmodule PrismaticWeb.SelfHealing.DiagnosticEngineTest do
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.SelfHealing.DiagnosticEngine

  test "get_frequent_errors/0 returns error list" do
    result = DiagnosticEngine.get_frequent_errors()
    assert is_list(result)
    assert Enum.all?(result, &is_map/1)
  end

  test "get_slow_modules/0 returns module list" do
    result = DiagnosticEngine.get_slow_modules()
    assert is_list(result)
    assert Enum.all?(result, &is_map/1)
  end
end
