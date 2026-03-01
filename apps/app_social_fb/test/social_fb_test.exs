defmodule SocialFbTest do
  use ExUnit.Case

  test "module is loaded" do
    assert Code.ensure_loaded?(AppSocialFb)
  end

  test "exports expected functions" do
    functions = AppSocialFb.__info__(:functions)
    assert {:get_profile, 1} in functions
    assert {:get_profile, 2} in functions
    assert {:get_profile, 3} in functions
    assert {:get_posts, 1} in functions
    assert {:get_posts, 2} in functions
    assert {:get_friends, 1} in functions
    assert {:get_friends, 2} in functions
    assert {:get_page, 2} in functions
    assert {:get_page, 3} in functions
    assert {:get_page_posts, 2} in functions
    assert {:get_page_posts, 3} in functions
  end
end
