defmodule SocialDriverTest do
  use ExUnit.Case
  doctest AppSocialDriver

  test "greets the world" do
    assert AppSocialDriver.hello() == :world
  end
end
