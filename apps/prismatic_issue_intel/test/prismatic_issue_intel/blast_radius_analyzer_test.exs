defmodule PrismaticIssueIntel.BlastRadiusAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.BlastRadiusAnalyzer
  alias PrismaticIssueIntel.Issue.BlastRadius

  describe "analyze/2" do
    test "infers API system for Api.* modules" do
      modules = [
        %{module: "PrismaticApi.Endpoint", file: "x.ex", confidence: :high}
      ]

      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p1)

      assert %BlastRadius{} = result
      assert "API request lifecycle" in result.potentially_affected_systems
      assert result.external_consumer_impact == :outage
    end

    test "infers Auth security boundary for Auth/Security modules" do
      modules = [
        %{module: "PrismaticApi.Security.AuthorizationGuard", file: "x.ex", confidence: :high}
      ]

      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p1)

      assert "Authorization middleware pipeline" in result.potentially_affected_systems
      assert "session_tokens" in result.data_at_risk
      assert "audit_trails" in result.data_at_risk
    end

    test "transitive_module_count = length(modules) when no source_graph provided" do
      modules = [
        %{module: "A", file: "a.ex", confidence: :high},
        %{module: "B", file: "b.ex", confidence: :high}
      ]

      result = BlastRadiusAnalyzer.analyze(modules)

      assert result.transitive_module_count == 2
    end

    test "transitive count uses SourceGraph when provided" do
      tmp_dir =
        Path.join(
          System.tmp_dir!(),
          "blast_radius_analyzer_test_#{:erlang.unique_integer([:positive])}"
        )

      File.mkdir_p!(tmp_dir)
      on_exit(fn -> File.rm_rf!(tmp_dir) end)

      a_path = Path.join(tmp_dir, "a.ex")
      b_path = Path.join(tmp_dir, "b.ex")
      c_path = Path.join(tmp_dir, "c.ex")

      File.write!(a_path, "defmodule G.A do\n  alias G.B\nend\n")
      File.write!(b_path, "defmodule G.B do\n  alias G.C\nend\n")
      File.write!(c_path, "defmodule G.C do\nend\n")

      {:ok, source_graph} = PrismaticIssueIntel.SourceGraph.from_files([a_path, b_path, c_path])

      modules = [%{module: "G.A", file: a_path, confidence: :high}]

      result = BlastRadiusAnalyzer.analyze(modules, source_graph: source_graph, max_depth: 5)

      assert result.transitive_module_count >= 3
    end

    test "external_consumer_impact = :outage for P0/P1 API breakage" do
      modules = [%{module: "PrismaticApi.Endpoint", file: "x.ex", confidence: :high}]
      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p0)
      assert result.external_consumer_impact == :outage
    end

    test "external_consumer_impact = :degraded for P2 API breakage" do
      modules = [%{module: "PrismaticApi.Endpoint", file: "x.ex", confidence: :high}]
      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p2)
      assert result.external_consumer_impact == :degraded
    end

    test "external_consumer_impact = :none for unrelated subsystem" do
      modules = [%{module: "PrismaticUtils.MathHelpers", file: "x.ex", confidence: :high}]
      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p2)
      assert result.external_consumer_impact == :none
    end

    test "worst_case_scenario is non-empty + ≥40 chars (BlastRadius validator passes)" do
      modules = [%{module: "PrismaticApi.Endpoint", file: "x.ex", confidence: :high}]
      result = BlastRadiusAnalyzer.analyze(modules, default_severity: :p1)
      assert byte_size(result.worst_case_scenario) >= 40
      assert :ok = BlastRadius.validate(result)
    end
  end
end
