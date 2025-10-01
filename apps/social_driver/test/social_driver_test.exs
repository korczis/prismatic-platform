defmodule SocialDriverTest do
  use ExUnit.Case
  doctest SocialDriver

  test "greets the world" do
    assert SocialDriver.hello() == :world
  end
end
