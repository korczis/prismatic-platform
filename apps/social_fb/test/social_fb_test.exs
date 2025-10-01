defmodule SocialFbTest do
  use ExUnit.Case
  doctest SocialFb

  test "greets the world" do
    assert SocialFb.hello() == :world
  end
end
