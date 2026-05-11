defmodule PrismaticIssueIntel.RuntimeStateAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.RuntimeState
  alias PrismaticIssueIntel.RuntimeStateAnalyzer

  describe "analyze/2" do
    test "Auth modules → high missing_config risk (fail-closed)" do
      modules = [
        %{module: "PrismaticApi.Security.AuthorizationGuard", file: "x.ex", confidence: :high}
      ]

      result = RuntimeStateAnalyzer.analyze(modules)

      assert %RuntimeState{} = result
      assert result.missing_config.risk == :high
      assert result.missing_config.expected =~ "Fail closed"
    end

    test "Repo modules → critical partial_dependency_outage risk" do
      modules = [%{module: "PrismaticApi.Repo", file: "x.ex", confidence: :high}]
      result = RuntimeStateAnalyzer.analyze(modules)
      assert result.partial_dependency_outage.risk == :critical
    end

    test "Telemetry modules → low risk across all states" do
      modules = [%{module: "PrismaticApi.Telemetry.Pipeline", file: "x.ex", confidence: :high}]
      result = RuntimeStateAnalyzer.analyze(modules)
      assert result.cold_startup.risk == :low
      assert result.hot_reload.risk == :low
      assert result.missing_config.risk == :low
    end

    test "Distributed modules → distributed_node_behavior populated" do
      modules = [%{module: "Phoenix.PubSub.Consumer", file: "x.ex", confidence: :high}]
      result = RuntimeStateAnalyzer.analyze(modules)
      assert is_binary(result.distributed_node_behavior)
      assert result.distributed_node_behavior =~ "Multi-node"
    end

    test "Non-distributed modules → distributed_node_behavior nil" do
      modules = [%{module: "PrismaticApi.Endpoint", file: "x.ex", confidence: :high}]
      result = RuntimeStateAnalyzer.analyze(modules)
      assert is_nil(result.distributed_node_behavior)
    end

    test "supervision_tree_impact infers from API/Web prefixes" do
      modules = [
        %{module: "PrismaticApi.Security.Guard", file: "x.ex", confidence: :high},
        %{module: "PrismaticWeb.UserController", file: "y.ex", confidence: :high}
      ]

      result = RuntimeStateAnalyzer.analyze(modules)

      assert "PrismaticApi.Security.Supervisor" in result.supervision_tree_impact or
               "PrismaticApi.Supervisor" in result.supervision_tree_impact

      assert is_list(result.supervision_tree_impact)
    end

    test "result passes RuntimeState.validate/1 (all 4 states have non-empty expected)" do
      modules = [%{module: "Some.Random.Module", file: "x.ex", confidence: :high}]
      result = RuntimeStateAnalyzer.analyze(modules)
      assert :ok = RuntimeState.validate(result)
    end

    test "max_risk aggregates from multiple modules" do
      modules = [
        %{module: "PrismaticApi.Security.Guard", file: "x.ex", confidence: :high},
        %{module: "PrismaticApi.Telemetry.Pipeline", file: "y.ex", confidence: :high}
      ]

      result = RuntimeStateAnalyzer.analyze(modules)
      # Auth module's :high should dominate Telemetry's :low
      assert result.missing_config.risk == :high
    end
  end
end
