defmodule PrismaticWeb.EndpointTest do
  @moduledoc """
  Top-level test surface for `PrismaticWeb.Endpoint`.

  Per TACH doctrine, every `lib/foo.ex` requires a matching
  `test/foo_test.exs`. This file pins the module's basic shape and the
  presence of its exported helpers. Per-concern detail tests live in
  sibling files:

    * `endpoint_binding_test.exs` — IP-family binding contract for
      `primary_bind_ip/1`
    * `endpoint_sockets_test.exs` — socket mount contract for `/socket`,
      `/socket/visitor`, `/live`
  """

  use ExUnit.Case, async: true

  @moduletag :endpoint
  @moduletag :unit

  test "endpoint module is loaded and uses Phoenix.Endpoint" do
    assert Code.ensure_loaded?(PrismaticWeb.Endpoint)
    assert function_exported?(PrismaticWeb.Endpoint, :url, 0)
    assert function_exported?(PrismaticWeb.Endpoint, :static_url, 0)
  end

  test "primary_bind_ip/1 is exported for per-env binding lookups" do
    assert function_exported?(PrismaticWeb.Endpoint, :primary_bind_ip, 1)
  end
end
