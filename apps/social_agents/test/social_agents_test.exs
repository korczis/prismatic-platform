defmodule SocialAgentsTest do
  use ExUnit.Case
  doctest SocialAgents

  test "greets the world" do
    assert SocialAgents.hello() == :world
  end
end
