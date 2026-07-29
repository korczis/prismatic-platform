defmodule Prismatic.Mycelium.CommanderPatternFlowsTest do
  @moduledoc """
  Pins what counts as a pattern flow.

  🇨🇿 Proč tento test existuje:
    `Propagator` vrací i odmítnuté dvojice (`status: :rejected`, `confidence: 0.0`) —
    zejména `reason: :same_domain`, které vznikne u každého zdroje, protože výchozí
    seznam cílů je `@domains` a obsahuje tedy i zdroj sám. Agregace je dřív počítala
    jako plnohodnotné propagace: nafukovaly `count` a stahovaly `avg_confidence` k nule.
    Ostrý běh tím navíc hlásil jiné toky než dry-run, který filtruje přes
    `compatible_domains/1` ještě předtím, než nějaký tok vůbec sestaví.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Commander

  defp result(source, target, status, confidence, reason \\ nil) do
    %{
      source_domain: source,
      target_domain: target,
      status: status,
      confidence: confidence,
      adaptation_type: :none,
      reason: reason
    }
  end

  describe "build_pattern_flows/2" do
    test "same-domain rejections never become flows" do
      results = [
        result(:osint, :osint, :rejected, 0.0, :same_domain),
        result(:nabla, :nabla, :rejected, 0.0, :same_domain)
      ]

      assert Commander.build_pattern_flows(results, false) == []
    end

    test "rejections are excluded from count and average confidence" do
      results = [
        result(:osint, :nabla, :success, 0.9),
        result(:osint, :nabla, :success, 0.7),
        # Would drag the mean to 0.5333 and inflate the count to 3.
        result(:osint, :nabla, :rejected, 0.0, :adaptation_failed)
      ]

      assert [flow] = Commander.build_pattern_flows(results, false)

      assert flow.source == :osint
      assert flow.target == :nabla
      assert flow.count == 2
      assert flow.avg_confidence == 0.8
    end

    test "conflicts are not flows either" do
      results = [
        result(:osint, :nabla, :success, 0.6),
        result(:osint, :nabla, :conflict, 0.95)
      ]

      assert [flow] = Commander.build_pattern_flows(results, false)
      assert flow.count == 1
      assert flow.avg_confidence == 0.6
    end

    test "groups by source and target pair" do
      results = [
        result(:osint, :nabla, :success, 0.8),
        result(:osint, :catch, :success, 0.4),
        result(:nabla, :catch, :success, 0.6),
        result(:osint, :nabla, :success, 0.6)
      ]

      flows = Commander.build_pattern_flows(results, false)
      by_pair = Map.new(flows, &{{&1.source, &1.target}, &1})

      assert map_size(by_pair) == 3
      assert by_pair[{:osint, :nabla}].count == 2
      assert by_pair[{:osint, :nabla}].avg_confidence == 0.7
      assert by_pair[{:osint, :catch}].count == 1
      assert by_pair[{:nabla, :catch}].avg_confidence == 0.6
    end

    test "an all-rejected result set yields no flows rather than zero-confidence ones" do
      results = [
        result(:storage, :web, :rejected, 0.0, :incompatible),
        result(:web, :storage, :rejected, 0.0, :incompatible)
      ]

      assert Commander.build_pattern_flows(results, false) == []
    end

    test "an empty result set is an empty flow list" do
      assert Commander.build_pattern_flows([], false) == []
    end
  end
end
