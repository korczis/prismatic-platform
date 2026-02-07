defmodule AiDriftTest do
  use ExUnit.Case
  doctest AppAiDrift

  test "greets the world" do
    assert AppAiDrift.hello() == :world
  end
end
