defmodule PrismaticStorage.ApplicationTest do
  use ExUnit.Case, async: false

  test "application supervision tree is running" do
    # Application is already started by Mix, so we just verify processes are running
    # Registry and Registry-based GenServer should be started
    assert Process.whereis(PrismaticStorage.AdapterRegistry) != nil
    assert Process.whereis(PrismaticStorage.Registry) != nil
  end
end
