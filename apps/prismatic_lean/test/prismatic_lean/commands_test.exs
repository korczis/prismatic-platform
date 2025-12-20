defmodule PrismaticLean.CommandsTest do
  use ExUnit.Case, async: true

  alias PrismaticLean.Commands

  test "run_lean_code/1 with valid lean code" do
    lean_code = "theorem hello_world : 2 + 2 = 4 := rfl"
    assert {:ok, _} = Commands.run_lean_code(lean_code)
  end

  test "run_lean_code/1 with invalid lean code" do
    assert {:error, _} = Commands.run_lean_code("this is not valid lean code")
  end
end
