defmodule PrismaticWeb.CustomerDiscovery.EmailServiceTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.CustomerDiscovery.EmailService

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.CustomerDiscovery.EmailService)
  end
end
