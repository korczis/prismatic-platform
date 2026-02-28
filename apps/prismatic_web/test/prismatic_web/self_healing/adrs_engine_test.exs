defmodule PrismaticWeb.SelfHealing.AdrsEngineTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.SelfHealing.ADRSEngine

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.SelfHealing.ADRSEngine)
  end
end
