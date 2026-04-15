defmodule PrismaticWeb.Components.DD.ConfidenceLens.HeroTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Hero`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Hero

  test "module is loaded" do
    assert Code.ensure_loaded?(Hero)
  end

  test "components are exported" do
    assert function_exported?(Hero, :lens_hero, 1)
    assert function_exported?(Hero, :doctrine_caption, 1)
  end
end
