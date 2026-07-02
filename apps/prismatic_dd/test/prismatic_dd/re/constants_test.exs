defmodule PrismaticDd.RE.ConstantsTest do
  @moduledoc """
  Pure tests for `PrismaticDd.RE.Constants` — the single source of truth for the
  RE engine's shared modelling constants. Asserts the exact documented values
  and the band ordering invariant.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Constants

  doctest PrismaticDd.RE.Constants

  describe "realization band" do
    test "realization_low/0 is 0.90 (deeper-discount end)" do
      assert Constants.realization_low() == 0.90
    end

    test "realization_high/0 is 0.97 (light-discount end)" do
      assert Constants.realization_high() == 0.97
    end

    test "low edge is strictly below high edge (valid band)" do
      assert Constants.realization_low() < Constants.realization_high()
    end
  end

  describe "adequacy + tolerance + coverage floors" do
    test "min_sample/0 is 8" do
      assert Constants.min_sample() == 8
      assert is_integer(Constants.min_sample())
    end

    test "tolerance/0 is 0.03" do
      assert Constants.tolerance() == 0.03
    end

    test "coverage_floor/0 is 0.4" do
      assert Constants.coverage_floor() == 0.4
    end
  end
end
