defmodule AiDriftWebTest do
  use ExUnit.Case
  doctest AppAiDriftWeb

  test "greets the world" do
    assert AppAiDriftWeb.hello() == :world
  end
end
