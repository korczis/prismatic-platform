defmodule PrismaticWeb.Components.LandingSectionTest do
  @moduledoc """
  Smoke tests for PrismaticWeb.Components.LandingSection.

  Landing section is rendered both during HTTP dead-render (with
  skeleton data) and after LiveView socket connects (with bundled
  data). See B5 commit body for the connected?(socket) gating pattern.
  """

  use ExUnit.Case, async: true

  test "component module loads successfully" do
    assert Code.ensure_loaded?(PrismaticWeb.Components.LandingSection)
  end
end
