defmodule Credo.Check.Regression.ForbiddenAbsoluteUrlsTest do
  use Credo.Test.Case

  test "check exists" do
    assert Code.ensure_loaded?(Credo.Check.Regression.ForbiddenAbsoluteUrls)
  end
end
