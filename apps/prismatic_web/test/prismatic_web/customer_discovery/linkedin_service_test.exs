defmodule PrismaticWeb.CustomerDiscovery.LinkedinServiceTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.CustomerDiscovery.LinkedInService

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.CustomerDiscovery.LinkedInService)
  end
end
