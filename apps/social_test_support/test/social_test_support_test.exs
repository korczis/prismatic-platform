defmodule SocialTestSupportTest do
  use ExUnit.Case
  doctest SocialTestSupport

  test "greets the world" do
    assert SocialTestSupport.hello() == :world
  end
end
