defmodule Credo.Check.Regression.ForbiddenAbsoluteUrlsTest do
  use Credo.Test.Case

  test "check exists" do
    assert Credo.Check.Regression.ForbiddenAbsoluteUrls
  end
end
