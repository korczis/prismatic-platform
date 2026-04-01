defmodule PrismaticWeb.Logger.FileBackendTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Logger.FileBackend)
  end
end
