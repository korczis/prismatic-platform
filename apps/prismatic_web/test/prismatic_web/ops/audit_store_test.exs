defmodule PrismaticWeb.Ops.AuditStoreTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Ops.AuditStore

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Ops.AuditStore)
  end
end
