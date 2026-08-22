defmodule PrismaticConversations.ApplicationTest do
  @moduledoc """
  Tests that the application's supervision tree started correctly.
  """
  use ExUnit.Case, async: true

  test "the supervisor is running" do
    assert Process.whereis(PrismaticConversations.Supervisor) |> is_pid()
  end

  test "the Providers.Registry child is running under the supervisor" do
    assert Process.whereis(PrismaticConversations.Providers.Registry) |> is_pid()
  end
end
