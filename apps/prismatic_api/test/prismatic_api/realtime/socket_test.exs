defmodule PrismaticApi.Realtime.SocketTest do
  @moduledoc """
  Tests for the PrismaticApi WebSocket.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Realtime.Socket

  describe "connect/3" do
    test "module exists and defines connect callback" do
      assert function_exported?(Socket, :connect, 3)
    end
  end

  describe "id/1" do
    test "module defines id callback" do
      assert function_exported?(Socket, :id, 1)
    end
  end
end
