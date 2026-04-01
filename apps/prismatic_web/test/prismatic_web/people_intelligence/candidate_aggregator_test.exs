defmodule PrismaticWeb.PeopleIntelligence.CandidateAggregatorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.PeopleIntelligence.CandidateAggregator)
  end
end
