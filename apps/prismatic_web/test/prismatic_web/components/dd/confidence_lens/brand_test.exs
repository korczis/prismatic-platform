defmodule PrismaticWeb.Components.DD.ConfidenceLens.BrandTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Brand`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Brand

  test "module is loaded" do
    assert Code.ensure_loaded?(Brand)
  end

  test "brand_footer/1 is exported" do
    assert function_exported?(Brand, :brand_footer, 1)
  end
end
