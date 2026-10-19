defmodule PrismaticOsintSources.Adapters.Czech.ExecutorsPropertyTest do
  @moduledoc """
  Property tests for `PrismaticOsintSources.Adapters.Czech.Executors` (GitLab #2105).

  No public enforcement register is wired, so no input may produce a result that reads as
  "no enforcement proceedings". The previous properties asserted
  `result != nil or is_nil(result)`, which no result can fail.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Executors

  @tag :property
  property "search/2 and search_debtor/1 answer :not_implemented for every name" do
    check all(name <- StreamData.string(:printable)) do
      assert Executors.search(name) == {:error, :not_implemented}
      assert Executors.search_debtor(name) == {:error, :not_implemented}
    end
  end

  @tag :property
  property "get_details/2 and get_proceeding_details/1 answer :not_implemented" do
    check all(case_number <- StreamData.string(:printable)) do
      assert Executors.get_details(case_number) == {:error, :not_implemented}
      assert Executors.get_proceeding_details(case_number) == {:error, :not_implemented}
    end
  end
end
