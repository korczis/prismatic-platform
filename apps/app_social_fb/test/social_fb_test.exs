defmodule SocialFbTest do
  use ExUnit.Case
  doctest AppSocialFb

  test "greets the world" do
    assert AppSocialFb.hello() == :world
  end
end
