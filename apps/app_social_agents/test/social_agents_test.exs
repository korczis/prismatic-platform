defmodule SocialAgentsTest do
  use ExUnit.Case
  doctest AppSocialAgents

  test "greets the world" do
    assert AppSocialAgents.hello() == :world
  end
end
