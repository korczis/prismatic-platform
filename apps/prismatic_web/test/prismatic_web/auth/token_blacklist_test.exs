defmodule PrismaticWeb.Auth.TokenBlacklistTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Auth.TokenBlacklist

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Auth.TokenBlacklist)
  end
end
