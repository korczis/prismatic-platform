defmodule PrismaticWeb.EndpointSocketsTest do
  @moduledoc """
  Regression: prove the three websocket transports stay registered on the
  endpoint. Accidental removal of any `socket "/live"`/`/socket`/`/socket/visitor`
  declaration in `endpoint.ex` would silently break LiveView, real-time
  channels, or visitor tracking respectively — these tests fail loudly instead.
  """
  use ExUnit.Case, async: true

  setup_all do
    %{sockets: PrismaticWeb.Endpoint.__sockets__()}
  end

  test "LiveView socket is registered at /live", %{sockets: sockets} do
    assert Enum.any?(sockets, fn
             {"/live", Phoenix.LiveView.Socket, _opts} -> true
             _ -> false
           end),
           "Phoenix.LiveView.Socket missing from endpoint at /live — websocket transport broken"
  end

  test "UserSocket (channels) is registered at /socket", %{sockets: sockets} do
    assert Enum.any?(sockets, fn
             {"/socket", PrismaticWeb.UserSocket, _opts} -> true
             _ -> false
           end),
           "PrismaticWeb.UserSocket missing from endpoint at /socket"
  end

  test "VisitorSocket is registered at /socket/visitor", %{sockets: sockets} do
    assert Enum.any?(sockets, fn
             {"/socket/visitor", PrismaticWeb.VisitorSocket, _opts} -> true
             _ -> false
           end),
           "PrismaticWeb.VisitorSocket missing from endpoint at /socket/visitor"
  end
end
