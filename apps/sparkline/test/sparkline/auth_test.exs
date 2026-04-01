defmodule Sparkline.AuthTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Auth)
  end
end
