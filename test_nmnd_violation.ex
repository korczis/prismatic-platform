defmodule TestNmndViolation do
  def test_enum_random do
    # This should be caught by EnumRandomInProduction check
    list = [1, 2, 3, 4]
    Enum.random(list)
  end

  def test_io_puts do
    # This should be caught by IoPutsInProduction check
    IO.puts("Debug message")
  end
end