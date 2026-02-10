defmodule PrismaticAcademyTest do
  use ExUnit.Case
  doctest PrismaticAcademy

  test "list_cases returns ok tuple" do
    {:ok, cases} = PrismaticAcademy.list_cases()
    assert is_list(cases)
  end
end
