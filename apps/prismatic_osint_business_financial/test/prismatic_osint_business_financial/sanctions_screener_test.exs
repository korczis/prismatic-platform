defmodule PrismaticOsintBusinessFinancial.SanctionsScreenerTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.SanctionsScreener

  doctest SanctionsScreener

  # The aggregation is where "not sanctioned" and "not screened" used to
  # collapse into the same map. Every test below drives it directly with
  # synthetic per-list results — the screen_* entry points reach the network, so
  # they cannot assert anything about a specific failure mode.
  describe "aggregate/2 — a failed list is not a clean list" do
    test "a single unreachable list makes the whole screen incomplete" do
      results = %{
        ofac: %{match: false, confidence: :none, matches: []},
        eu: %{match: false, confidence: :none, matches: []},
        un: %{match: false, confidence: :screen_failed, matches: [], error: :econnrefused}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})

      assert verdict.match == false
      assert verdict.complete == false
      assert verdict.failed_lists == [:un]
      assert Enum.sort(verdict.screened_lists) == [:eu, :ofac]
    end

    test "screened_lists names only the lists that answered, never a fixed triple" do
      results = %{
        ofac: %{match: false, confidence: :screen_failed, matches: [], error: :timeout},
        eu: %{match: false, confidence: :screen_failed, matches: [], error: :timeout},
        un: %{match: false, confidence: :screen_failed, matches: [], error: :timeout}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})

      # Nothing was screened at all. The old code reported [:ofac, :eu, :un].
      assert verdict.screened_lists == []
      assert Enum.sort(verdict.failed_lists) == [:eu, :ofac, :un]
      assert verdict.complete == false
    end

    test "all lists answering clean is complete, with no failed lists" do
      results = %{
        ofac: %{match: false, confidence: :none, matches: []},
        eu: %{match: false, confidence: :none, matches: []},
        un: %{match: false, confidence: :none, matches: []}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})

      assert verdict.match == false
      assert verdict.complete == true
      assert verdict.failed_lists == []
      assert Enum.sort(verdict.screened_lists) == [:eu, :ofac, :un]
    end

    test "a hit on a reachable list still reports the list that failed" do
      results = %{
        ofac: %{
          match: true,
          confidence: :high,
          matches: [%{name: "SANCTIONED PARTY"}],
          source: "OFAC SDN"
        },
        eu: %{match: false, confidence: :screen_failed, matches: [], error: :parse_failed}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "SANCTIONED PARTY"})

      assert verdict.match == true
      assert verdict.confidence == :high
      assert verdict.failed_lists == [:eu]
      assert verdict.complete == false
      assert [%{sanctions_source: :ofac}] = verdict.matches
    end

    test "a failed list never contributes confidence to a no-match verdict" do
      results = %{
        ofac: %{match: false, confidence: :screen_failed, matches: [], error: :timeout},
        eu: %{match: false, confidence: :none, matches: []}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})

      assert verdict.confidence == :none
      refute verdict.match
    end

    # Regression: OfacSdn/UNSanctions report a review-band near-miss as
    # `match: false, confidence: :review` rather than folding it into
    # `match: true`. The aggregation used to filter on `match` alone, which
    # silently dropped these candidates from `all_matches` — a near-miss
    # correctly graded by the adapter never reached a caller that only
    # checked `verdict.match`, undoing the fix one layer up.
    test "a review-band near-miss is surfaced, not silently dropped" do
      results = %{
        ofac: %{
          match: false,
          confidence: :review,
          matches: [%{name: "MOHAMMED AL-BARADAR", similarity_score: 0.85}]
        },
        eu: %{match: false, confidence: :none, matches: []},
        un: %{match: false, confidence: :none, matches: []}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "Muhammad Baradar"})

      refute verdict.match
      assert verdict.needs_review
      assert [%{name: "MOHAMMED AL-BARADAR", sanctions_source: :ofac}] = verdict.review_matches
      assert verdict.matches == []
    end

    test "a review-band near-miss alongside an unrelated auto-reported match keeps both" do
      results = %{
        ofac: %{
          match: true,
          confidence: :high,
          matches: [%{name: "SANCTIONED PARTY"}]
        },
        eu: %{
          match: false,
          confidence: :review,
          matches: [%{name: "NEAR MISS ENTITY"}]
        }
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "Query"})

      assert verdict.match
      assert verdict.needs_review
      assert [%{name: "SANCTIONED PARTY", sanctions_source: :ofac}] = verdict.matches
      assert [%{name: "NEAR MISS ENTITY", sanctions_source: :eu}] = verdict.review_matches
    end

    test "no matches and no review candidates reports needs_review: false" do
      results = %{
        ofac: %{match: false, confidence: :none, matches: []},
        eu: %{match: false, confidence: :none, matches: []}
      }

      assert {:ok, verdict} = SanctionsScreener.aggregate(results, %{name: "ACME"})

      refute verdict.match
      refute verdict.needs_review
      assert verdict.review_matches == []
    end
  end

  # The three tests below reach real adapters. They crashed on every run before
  # this change — Registry.lookup on PrismaticOsintCore.CircuitBreakerRegistry
  # raised ArgumentError because that registry belongs to :prismatic_osint_core,
  # which this app's test run never starts. They asserted nothing; the suite
  # simply reported three failures.
  #
  # Application.ensure_all_started(:prismatic_osint_core) does not work here
  # either: it drags in :excoveralls, a test-only dependency with no built .app
  # in this app's env. Starting the two processes the adapters actually reach
  # for — the registry, and the dynamic supervisor the mixin starts each breaker
  # under — is enough, and does not depend on the umbrella dep tree.
  #
  # With no network every list fails, which is a real outcome the assertions
  # below cover: complete must then be false and screened_lists empty.
  defp start_circuit_breaker_infrastructure do
    ok_or_already(
      Registry.start_link(keys: :unique, name: PrismaticOsintCore.CircuitBreakerRegistry)
    )

    ok_or_already(PrismaticOsintCore.CircuitBreakerSupervisor.start_link([]))
  end

  defp ok_or_already({:ok, _pid}), do: :ok
  defp ok_or_already({:error, {:already_started, _pid}}), do: :ok

  describe "screen_entity/1" do
    setup do
      start_circuit_breaker_infrastructure()
    end

    @tag :external
    test "returns a verdict that names what it actually screened" do
      entity = %{name: "Test Entity", country: "US"}

      assert {:ok, result} = SanctionsScreener.screen_entity(entity)
      assert is_boolean(result.match)
      assert result.confidence in [:none, :low, :medium, :high]
      assert is_list(result.matches)

      # Not the hardcoded [:ofac, :eu, :un] this used to assert: in a sandbox
      # with no network every list fails, and the old assertion passed anyway —
      # which is precisely the bug it was supposed to be covering.
      assert Enum.all?(result.screened_lists, &(&1 in [:ofac, :eu, :un]))
      assert result.complete == (result.failed_lists == [])
    end
  end

  describe "screen_individual/2 and screen_company/2" do
    setup do
      start_circuit_breaker_infrastructure()
    end

    @tag :external
    test "screen_individual/2 screens with nationality" do
      assert {:ok, result} = SanctionsScreener.screen_individual("John Doe", nationality: "US")
      assert Map.has_key?(result, :match)
      assert Map.has_key?(result, :complete)
    end

    @tag :external
    test "screen_company/2 screens with country" do
      assert {:ok, result} = SanctionsScreener.screen_company("ACME Corp", country: "US")
      assert Map.has_key?(result, :match)
      assert Map.has_key?(result, :complete)
    end
  end
end
