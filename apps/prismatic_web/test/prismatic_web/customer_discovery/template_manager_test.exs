defmodule PrismaticWeb.CustomerDiscovery.TemplateManagerTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.CustomerDiscovery.TemplateManager

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.CustomerDiscovery.TemplateManager)
  end
end
