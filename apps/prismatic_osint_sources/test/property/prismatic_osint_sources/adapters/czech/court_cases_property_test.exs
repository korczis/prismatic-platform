defmodule PrismaticOsintSources.Adapters.Czech.CourtCasesPropertyTest do
  @moduledoc """
  Property tests for `PrismaticOsintSources.Adapters.Czech.CourtCases` (GitLab #2105).

  The adapter cannot answer any lookup (Infosoud has no party-name search), so no input may
  produce a result that reads as "no court cases". The previous properties asserted
  `result != nil or is_nil(result)`, which no result can fail.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.CourtCases

  @tag :property
  property "search/2 answers :not_implemented for every query and case type" do
    check all(
            query <- StreamData.string(:printable),
            case_type <- StreamData.member_of([:civil, :criminal, :administrative])
          ) do
      assert CourtCases.search(query, case_type: case_type) == {:error, :not_implemented}
    end
  end

  @tag :property
  property "the party-name searches never answer {:ok, _}" do
    check all(name <- StreamData.string(:printable)) do
      assert CourtCases.search_civil(name) == {:error, :not_implemented}
      assert CourtCases.search_criminal(name) == {:error, :not_implemented}
      assert CourtCases.search_administrative(name) == {:error, :not_implemented}
    end
  end

  @tag :property
  property "get_details/2 and get_case_details/1 answer :not_implemented" do
    check all(case_number <- StreamData.string(:printable)) do
      assert CourtCases.get_details(case_number) == {:error, :not_implemented}
      assert CourtCases.get_case_details(case_number) == {:error, :not_implemented}
    end
  end
end
