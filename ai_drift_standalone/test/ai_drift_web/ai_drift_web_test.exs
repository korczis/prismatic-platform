defmodule AiDriftWebTest do
  use ExUnit.Case
  doctest AiDriftWeb

  test "greets the world" do
    assert AiDriftWeb.hello() == :world
  end
end
