defmodule PrismaticFlatzone.ApplicationTest do
  use ExUnit.Case, async: true

  describe "supervision tree" do
    test "Cache GenServer is started by application supervisor" do
      assert is_pid(Process.whereis(PrismaticFlatzone.Cache))
    end

    test "Supervisor is named PrismaticFlatzone.Supervisor" do
      assert is_pid(Process.whereis(PrismaticFlatzone.Supervisor))
    end
  end
end
