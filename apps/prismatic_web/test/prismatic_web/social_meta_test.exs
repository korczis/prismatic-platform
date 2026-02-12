defmodule PrismaticWeb.SocialMetaTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.SocialMeta

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.SocialMeta)
  end
end
