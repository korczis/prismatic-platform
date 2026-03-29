defmodule AIAD.DoctorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(AIAD.Doctor)
  end
end
