defmodule SocialUiTest do
  use ExUnit.Case
  doctest SocialUi

  test "greets the world" do
    assert SocialUi.hello() == :world
  end
end
