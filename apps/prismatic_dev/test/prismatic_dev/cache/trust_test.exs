defmodule Prismatic.Dev.Cache.TrustTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Cache.Trust

  test "levels are ordered from least to most trusted" do
    assert Trust.levels() == [
             "LOCAL_UNVERIFIED",
             "LOCAL_VALIDATED",
             "CI_VALIDATED",
             "MAIN_BASELINE",
             "RELEASE_VALIDATED"
           ]

    ranks = Enum.map(Trust.levels(), &Trust.rank/1)
    assert ranks == Enum.sort(ranks)
    assert length(Enum.uniq(ranks)) == length(ranks)
  end

  test "valid?/1 accepts only known levels" do
    assert Enum.all?(Trust.levels(), &Trust.valid?/1)
    refute Trust.valid?("TRUSTED")
    refute Trust.valid?(nil)
  end

  test "rank/1 of an unknown level is below every known level" do
    assert Trust.rank("bogus") < Trust.rank("LOCAL_UNVERIFIED")
  end

  test "satisfies?/2 is reflexive and monotone, never downward" do
    for a <- Trust.levels(), b <- Trust.levels() do
      assert Trust.satisfies?(a, b) == Trust.rank(a) >= Trust.rank(b),
             "#{a} vs #{b}"
    end

    refute Trust.satisfies?("LOCAL_VALIDATED", "RELEASE_VALIDATED")
    assert Trust.satisfies?("RELEASE_VALIDATED", "LOCAL_UNVERIFIED")
  end

  test "an unknown actual level satisfies nothing" do
    refute Trust.satisfies?("bogus", "LOCAL_UNVERIFIED")
  end
end
