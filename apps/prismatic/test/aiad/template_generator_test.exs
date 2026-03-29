defmodule AIAD.TemplateGeneratorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(AIAD.TemplateGenerator)
  end
end
