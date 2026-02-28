defmodule PrismaticWeb.CustomerDiscovery.Calendar.GoogleCalendarClientTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.CustomerDiscovery.Calendar.GoogleCalendarClient

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.CustomerDiscovery.Calendar.GoogleCalendarClient)
  end
end
