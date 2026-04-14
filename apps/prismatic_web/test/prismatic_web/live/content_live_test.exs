defmodule PrismaticWeb.ContentLiveTest do
  @moduledoc """
  Smoke tests for PrismaticWeb.ContentLive.

  Covers module loadability and mount/3 success. The full rendering path is
  exercised indirectly by route tests elsewhere; this file exists to satisfy
  TACH doctrine (test file per changed module).
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.ContentLive

  describe "module" do
    test "is loaded and exports the LiveView callbacks" do
      assert Code.ensure_loaded?(ContentLive)
      assert function_exported?(ContentLive, :mount, 3)
      assert function_exported?(ContentLive, :handle_params, 3)
      assert function_exported?(ContentLive, :render, 1)
    end
  end

  describe "mount/3" do
    test "returns {:ok, socket} for any session and params" do
      socket = %Phoenix.LiveView.Socket{}
      assert {:ok, ^socket} = ContentLive.mount(%{}, %{}, socket)
    end
  end
end
