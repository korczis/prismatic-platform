defmodule SocialCoreTest do
  use ExUnit.Case
  doctest SocialCore

  test "greets the world" do
    assert SocialCore.hello() == :world
  end
end
