defmodule PrismaticPerimeter.Risk.UnifiedScorerTest do
  @moduledoc """
  End-to-end tests for `PrismaticPerimeter.Risk.UnifiedScorer`.

  Every test starts its own scorer instance on
  `PrismaticPerimeter.Test.Risk.FixtureSources` and drives it through the
  public API (`assess/2`, `calculate_risk/2`, `get_trend/2`, `compare/2`) with
  the `:server` option, so the assertions cover the real scoring path rather
  than hand-built copies of it.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.Test.Risk.FixtureSources

  @scored_profiles [:clean, :mixed, :all_critical, :production_shaped]

  setup do
    name = :"unified_scorer_test_#{System.unique_integer([:positive])}"
    pid = start_supervised!({UnifiedScorer, name: name, sources: FixtureSources})
    %{server: name, pid: pid}
  end

  defp assess!(domain, server) do
    assert {:ok, assessment} = UnifiedScorer.assess(domain, server: server)
    assessment
  end

  defp calculate!(domain, server) do
    assert {:ok, result} = UnifiedScorer.calculate_risk(domain, server: server)
    result
  end

  defp comparable(result), do: Map.take(result, [:score, :grade, :level, :factors])

  defp scripted_domain(profiles) do
    domain = "scripted-#{System.unique_integer([:positive])}.fixture.test"
    start_supervised!(FixtureSources.script(domain, profiles))
    domain
  end

  describe "instance options" do
    test "start_link registers the instance under :name", %{server: server, pid: pid} do
      assert GenServer.whereis(server) == pid
    end

    test "start_link refuses a sources module without the callbacks" do
      name = :"unified_scorer_invalid_#{System.unique_integer([:positive])}"

      assert {:error, reason} =
               start_supervised({UnifiedScorer, name: name, sources: Enum}, id: :invalid)

      assert inspect(reason) =~ "invalid_sources"
    end
  end

  describe "determinism" do
    for profile <- @scored_profiles do
      test "assess/2 on #{profile} gives the same score, grade and factors", %{server: server} do
        domain = FixtureSources.domain(unquote(profile))

        assert comparable(assess!(domain, server)) == comparable(assess!(domain, server))
      end

      test "calculate_risk/2 on #{profile} gives the same score, grade and factors",
           %{server: server} do
        domain = FixtureSources.domain(unquote(profile))

        assert comparable(calculate!(domain, server)) ==
                 comparable(calculate!(domain, server))
      end
    end
  end

  describe "assess/2 and calculate_risk/2 agree" do
    # Regression: calculate_risk/2 built its findings separately from assess/2.
    # It counted services without :protocol, which assess/2 skipped, added a
    # DNSSEC finding next to a :dnssec_not_enabled indicator, and never added
    # the zone-transfer finding, so the same domain got two different scores.
    for profile <- @scored_profiles do
      test "on #{profile} they give the same score and factor scores", %{server: server} do
        domain = FixtureSources.domain(unquote(profile))
        assessed = assess!(domain, server)
        calculated = calculate!(domain, server)

        assert calculated.score == assessed.score
        assert calculated.grade == assessed.grade

        assert Enum.map(calculated.factors, &{&1.name, &1.score, &1.finding_count}) ==
                 Enum.map(assessed.factors, &{&1.name, Float.round(&1.score, 3), length(&1.findings)})
      end
    end

    test "a service without :protocol is rated by its port", %{server: server} do
      domain = FixtureSources.domain(:production_shaped)

      for result <- [assess!(domain, server), calculate!(domain, server)] do
        network = Enum.find(result.factors, &(&1.name == :network_security))
        # Telnet (critical, 1.0) and SSH (high, 0.7) over the 5.0 normaliser.
        assert_in_delta network.score, 0.34, 1.0e-9
      end
    end
  end

  describe "calculate_risk/2 evidence chain" do
    test "holds one item per scored finding, with the scorer's rules", %{server: server} do
      result = calculate!(FixtureSources.domain(:production_shaped), server)
      chain = result.evidence_chain

      for factor <- result.factors do
        assert chain.factors[factor.name].item_count == factor.finding_count, "#{factor.name}"
      end

      assert evidence_of(chain, :network_security) == [
               {:critical, "Critical port exposed: 23"},
               {:high, "High-risk port exposed: 22"}
             ]

      assert evidence_of(chain, :dns_email_security) == [
               {:critical, "Zone transfer (AXFR) is enabled"},
               {:medium, "DNSSEC not enabled"},
               {:medium, "No DMARC record"},
               {:medium, "No SPF record"}
             ]
    end

    test "names the protocol only when the surface recorded one", %{server: server} do
      chain = calculate!(FixtureSources.domain(:all_critical), server).evidence_chain

      assert {:critical, "Critical port exposed: 23 (tcp)"} in evidence_of(chain, :network_security)
    end
  end

  defp evidence_of(chain, factor) do
    chain.factors[factor].items
    |> Enum.map(&{&1.severity, &1.description})
    |> Enum.sort()
  end

  describe "score range" do
    test "every score and factor score is a float in 0..1", %{server: server} do
      for profile <- @scored_profiles,
          result <- [
            assess!(FixtureSources.domain(profile), server),
            calculate!(FixtureSources.domain(profile), server)
          ] do
        assert is_float(result.score)
        assert result.score >= 0.0 and result.score <= 1.0, "#{profile}: #{result.score}"

        assert length(result.factors) == 7

        for factor <- result.factors do
          assert is_float(factor.score)
          assert factor.score >= 0.0 and factor.score <= 1.0, "#{profile}: #{inspect(factor)}"
        end
      end
    end
  end

  describe "grade_for_score/1" do
    test "maps the threshold boundaries exactly" do
      assert UnifiedScorer.grade_for_score(0.0) == :A
      assert UnifiedScorer.grade_for_score(0.10) == :A
      assert UnifiedScorer.grade_for_score(0.1001) == :B
      assert UnifiedScorer.grade_for_score(0.25) == :B
      assert UnifiedScorer.grade_for_score(0.2501) == :C
      assert UnifiedScorer.grade_for_score(0.45) == :C
      assert UnifiedScorer.grade_for_score(0.4501) == :D
      assert UnifiedScorer.grade_for_score(0.65) == :D
      assert UnifiedScorer.grade_for_score(0.6501) == :F
      assert UnifiedScorer.grade_for_score(1.0) == :F
    end
  end

  describe "fixture grades" do
    test "the clean fixture grades A", %{server: server} do
      domain = FixtureSources.domain(:clean)

      for result <- [assess!(domain, server), calculate!(domain, server)] do
        assert result.grade == :A
        assert result.score == 0.0
      end
    end

    test "the all-critical fixture grades F", %{server: server} do
      domain = FixtureSources.domain(:all_critical)

      assert %{grade: :F, level: :critical} = assess!(domain, server)
      assert %{grade: :F, level: :critical} = calculate!(domain, server)
    end

    test "the mixed fixture scores between clean and all-critical", %{server: server} do
      clean = assess!(FixtureSources.domain(:clean), server).score
      mixed = assess!(FixtureSources.domain(:mixed), server).score
      critical = assess!(FixtureSources.domain(:all_critical), server).score

      assert clean < mixed and mixed < critical
    end
  end

  describe "get_trend/2" do
    test "reports :degrading when the score rises over time", %{server: server} do
      domain = scripted_domain([:clean, :clean, :clean, :all_critical])
      for _ <- 1..6, do: assess!(domain, server)

      assert {:ok, trend} = UnifiedScorer.get_trend(domain, server: server)
      assert trend.data_count == 6
      assert trend.trend == :degrading
      assert trend.analysis.direction == :degrading
    end

    test "reports :improving when the score falls over time", %{server: server} do
      domain = scripted_domain([:all_critical, :all_critical, :all_critical, :clean])
      for _ <- 1..6, do: calculate!(domain, server)

      assert {:ok, trend} = UnifiedScorer.get_trend(domain, server: server)
      assert trend.trend == :improving
      assert trend.analysis.direction == :improving
    end

    test "reports :stable when the score does not move", %{server: server} do
      domain = scripted_domain([:mixed])
      for _ <- 1..4, do: assess!(domain, server)

      assert {:ok, %{trend: :stable, data_count: 4}} =
               UnifiedScorer.get_trend(domain, server: server)
    end
  end

  describe "compare/2" do
    test "returns one entry per domain, in order", %{server: server} do
      profiles = [:clean, :mixed, :all_critical, :compliance_error]
      domains = Enum.map(profiles, &FixtureSources.domain/1)

      assert {:ok, entries} = UnifiedScorer.compare(domains, server: server)
      assert Enum.map(entries, & &1.domain) == domains

      assert [
               %{assessment: %{grade: :A}},
               %{assessment: %{}},
               %{assessment: %{grade: :F}},
               %{error: {:compliance_assessment_failed, :assessor_unavailable}}
             ] = entries
    end
  end

  describe "compliance source failure" do
    # Regression: get_compliance_gaps/2 turned {:error, reason} into
    # {:ok, %{gaps: [], findings: []}}, so an assessor failure read as perfect
    # compliance and the domain still received a grade.
    test "assess/2 returns the failure instead of a grade", %{server: server} do
      domain = FixtureSources.domain(:compliance_error)

      assert {:error, {:compliance_assessment_failed, :assessor_unavailable}} =
               UnifiedScorer.assess(domain, server: server)
    end

    test "calculate_risk/2 returns the failure instead of a grade", %{server: server} do
      domain = FixtureSources.domain(:compliance_error)

      assert {:error, {:compliance_assessment_failed, :assessor_unavailable}} =
               UnifiedScorer.calculate_risk(domain, server: server)
    end

    test "a framework the assessor reports as :not_assessed is a failure", %{server: server} do
      domain = FixtureSources.domain(:clean)

      for call <- [&UnifiedScorer.assess/2, &UnifiedScorer.calculate_risk/2] do
        assert {:error, {:compliance_assessment_failed, {:frameworks_not_assessed, [:unsupported]}}} =
                 call.(domain, server: server, frameworks: [:nis2, :unsupported])
      end
    end

    test "an assessment without :frameworks is a failure, not a crash", %{server: server} do
      domain = FixtureSources.domain(:clean)

      assert {:error, {:compliance_assessment_failed, :malformed_assessment}} =
               UnifiedScorer.assess(domain, server: server, frameworks: [:malformed])

      assert Process.alive?(GenServer.whereis(server))
    end

    test "an assessment of no framework is a failure", %{server: server} do
      domain = FixtureSources.domain(:clean)

      assert {:error, {:compliance_assessment_failed, :no_framework_assessed}} =
               UnifiedScorer.assess(domain, server: server, frameworks: [])
    end

    test "a failed assessment leaves no trend entry", %{server: server} do
      domain = FixtureSources.domain(:compliance_error)
      assert {:error, _} = UnifiedScorer.assess(domain, server: server)

      assert {:ok, %{data_count: 0}} = UnifiedScorer.get_trend(domain, server: server)
    end
  end
end
