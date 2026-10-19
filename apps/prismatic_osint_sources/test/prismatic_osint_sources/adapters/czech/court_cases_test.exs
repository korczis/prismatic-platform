defmodule PrismaticOsintSources.Adapters.Czech.CourtCasesTest do
  @moduledoc """
  Regression tests for GitLab #2105: the Infosoud adapter returned `{:ok, []}` for pages it
  never read (a `404`, and the `200` Angular shell that the old endpoint redirects to).

  What the old endpoint answered is captured in `apps/prismatic/test/fixtures/infosoud/`
  (GitLab #2094, package E). The adapter now answers `{:error, :not_implemented}` for every
  lookup and contains no HTTP or HTML-parsing call at all, which the BEAM import table shows
  (with a positive control on an adapter that does make requests).
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CourtCases}

  doctest CourtCases

  @transport_modules [Req, Finch, Floki, Tesla, HTTPoison, :httpc, :hackney]

  # Remote functions a compiled module calls, read from its BEAM `imports` chunk.
  defp remote_calls(module) do
    {:ok, {^module, [imports: imports]}} = :beam_lib.chunks(:code.which(module), [:imports])
    imports
  end

  defp transport_calls(module) do
    Enum.filter(remote_calls(module), fn {mod, _fun, _arity} -> mod in @transport_modules end)
  end

  describe "the adapter sends no request" do
    test "positive control: the import table shows an adapter's HTTP calls" do
      assert Enum.any?(transport_calls(Ares), &match?({Req, _, _}, &1))
    end

    test "the adapter calls no HTTP client and no HTML parser" do
      assert transport_calls(CourtCases) == []
    end
  end

  describe "every lookup is a source failure, not an empty result" do
    test "search/2 for each case type" do
      for case_type <- [:civil, :criminal, :administrative] do
        assert CourtCases.search("ACME s.r.o.", case_type: case_type) ==
                 {:error, :not_implemented}
      end

      assert CourtCases.search("ACME s.r.o.") == {:error, :not_implemented}
    end

    test "search/2 by IČO, the way PrismaticCer.OSINT.SupplierRisk calls it" do
      assert CourtCases.search("00177041", search_type: :ico) == {:error, :not_implemented}
    end

    test "get_details/2 and get_case_details/1" do
      assert CourtCases.get_details("5 C 123/2024") == {:error, :not_implemented}
      assert CourtCases.get_case_details("5 C 123/2024") == {:error, :not_implemented}
    end

    test "the convenience searches" do
      assert CourtCases.search_civil("ACME s.r.o.") == {:error, :not_implemented}
      assert CourtCases.search_criminal("ACME s.r.o.") == {:error, :not_implemented}
      assert CourtCases.search_administrative("ACME s.r.o.") == {:error, :not_implemented}
    end

    test "health_check/0 does not report an adapter that cannot answer as healthy" do
      assert CourtCases.health_check() == {:error, :not_implemented}
    end
  end

  test "rate_limit_info/0 still answers the Source behaviour" do
    assert %Source.RateLimitStatus{limit: 0, remaining: 0, current_usage: +0.0} =
             CourtCases.rate_limit_info()
  end

  test "the registered tool says the source is not implemented" do
    assert CourtCases.get_tool_config().description =~ "Not implemented"
  end
end
