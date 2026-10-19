defmodule PrismaticOsintSources.Adapters.Czech.ExecutorsTest do
  @moduledoc """
  Regression tests for GitLab #2105: the exekuce.cz adapter returned `{:ok, []}` for a `404`
  page, for a page on which no selector matched and for a parse failure.

  What the site answered is captured in `apps/prismatic/test/fixtures/exekuce/` (GitLab
  #2094, package E): a WordPress article site with no debtor search and no office directory.
  The adapter now answers `{:error, :not_implemented}` for every lookup and contains no HTTP
  or HTML-parsing call at all, which the BEAM import table shows (with a positive control on
  an adapter that does make requests).
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.{Ares, Executors}

  doctest Executors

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
      assert transport_calls(Executors) == []
    end
  end

  describe "every lookup is a source failure, not an empty result" do
    test "search/2 and search_debtor/1" do
      assert Executors.search("ACME s.r.o.") == {:error, :not_implemented}
      assert Executors.search("ACME s.r.o.", limit: 5) == {:error, :not_implemented}
      assert Executors.search_debtor("ACME s.r.o.") == {:error, :not_implemented}
    end

    test "get_details/2 and get_proceeding_details/1" do
      assert Executors.get_details("120 EX 1/24") == {:error, :not_implemented}
      assert Executors.get_proceeding_details("120 EX 1/24") == {:error, :not_implemented}
    end

    test "list_executor_offices/0" do
      assert Executors.list_executor_offices() == {:error, :not_implemented}
    end

    test "health_check/0 does not report an adapter that cannot answer as healthy" do
      assert Executors.health_check() == {:error, :not_implemented}
    end
  end

  test "rate_limit_info/0 still answers the Source behaviour" do
    assert %Source.RateLimitStatus{limit: 0, remaining: 0, current_usage: +0.0} =
             Executors.rate_limit_info()
  end

  test "the registered tool says the source is not implemented" do
    assert Executors.get_tool_config().description =~ "Not implemented"
  end
end
