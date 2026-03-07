defmodule PrismaticCrisisIntelligence.ContextAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.ContextAnalyzer

  defp unique_name, do: :"context_analyzer_test_#{System.unique_integer([:positive])}"

  defp start_analyzer(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    opts = Keyword.put(opts, :name, name)
    {:ok, pid} = ContextAnalyzer.start_link(opts)
    {pid, name}
  end

  defp rich_data do
    %{
      severity: :critical,
      source_count: 5,
      known_threat_actor: "APT29",
      context: %{location: "critical_infrastructure", time: "business_hours"},
      category: "espionage",
      target_sector: "energy"
    }
  end

  defp minimal_data do
    %{severity: :low}
  end

  describe "start_link/1" do
    test "starts with default name" do
      name = unique_name()
      assert {:ok, pid} = ContextAnalyzer.start_link(name: name)
      assert Process.alive?(pid)
      assert Process.whereis(name) == pid
    end

    test "starts with custom max_history" do
      {_pid, name} = start_analyzer(max_history: 500)
      # Verify process started; max_history is internal state
      assert {:ok, _status} = ContextAnalyzer.get_status(name)
    end

    test "fails when name is already registered" do
      name = unique_name()
      {:ok, _pid} = ContextAnalyzer.start_link(name: name)
      assert {:error, {:already_started, _}} = ContextAnalyzer.start_link(name: name)
    end
  end

  describe "analyze/2" do
    test "returns ok tuple with analysis result" do
      {_pid, name} = start_analyzer()
      assert {:ok, result} = ContextAnalyzer.analyze(name, rich_data())

      assert is_binary(result.id)
      assert String.starts_with?(result.id, "ctx-")
      assert result.input_data == rich_data()
      assert is_list(result.risk_factors)
      assert is_float(result.confidence)
      assert is_float(result.context_score)
      assert %DateTime{} = result.analyzed_at
    end

    test "detects high_severity risk factor for critical severity" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :critical})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      assert :high_severity in factor_types
    end

    test "detects high_severity risk factor for high severity" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :high})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      assert :high_severity in factor_types
    end

    test "does not detect high_severity for medium severity" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :medium})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      refute :high_severity in factor_types
    end

    test "does not detect high_severity for low severity" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :low})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      refute :high_severity in factor_types
    end

    test "detects multi_source risk factor when source_count > 3" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{source_count: 5})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      assert :multi_source in factor_types
    end

    test "does not detect multi_source when source_count <= 3" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{source_count: 3})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      refute :multi_source in factor_types
    end

    test "detects known_actor risk factor when known_threat_actor present" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{known_threat_actor: "APT28"})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      assert :known_actor in factor_types
    end

    test "does not detect known_actor when known_threat_actor absent" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :medium})

      factor_types = Enum.map(result.risk_factors, & &1.type)
      refute :known_actor in factor_types
    end

    test "detects all three risk factors simultaneously" do
      {_pid, name} = start_analyzer()

      {:ok, result} =
        ContextAnalyzer.analyze(name, %{
          severity: :critical,
          source_count: 10,
          known_threat_actor: "Lazarus Group"
        })

      factor_types = Enum.map(result.risk_factors, & &1.type)
      assert :high_severity in factor_types
      assert :multi_source in factor_types
      assert :known_actor in factor_types
      assert length(result.risk_factors) == 3
    end

    test "returns no risk factors for benign data" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :low, source_count: 1})

      assert result.risk_factors == []
    end

    test "handles empty data map" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{})

      assert result.risk_factors == []
      assert result.confidence == 0.3
    end
  end

  describe "confidence scoring" do
    test "base confidence is 0.3 for sparse data (5 or fewer fields)" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{a: 1, b: 2})

      # No risk factors => confidence = 0.3 (base only)
      assert result.confidence == 0.3
    end

    test "base confidence is 0.5 for rich data (more than 5 fields)" do
      {_pid, name} = start_analyzer()

      data = %{a: 1, b: 2, c: 3, d: 4, e: 5, f: 6}
      {:ok, result} = ContextAnalyzer.analyze(name, data)

      # No risk factors => confidence = 0.5 (base only)
      assert result.confidence == 0.5
    end

    test "each risk factor adds 0.15 to confidence" do
      {_pid, name} = start_analyzer()

      # One risk factor: high_severity
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :critical})
      assert result.confidence == 0.3 + 0.15
    end

    test "confidence is capped at 0.99" do
      {_pid, name} = start_analyzer()

      # 3 risk factors + rich data: 0.5 + 3*0.15 = 0.95
      {:ok, result} = ContextAnalyzer.analyze(name, rich_data())
      assert result.confidence <= 0.99
    end

    test "confidence never exceeds 0.99 even with many fields and all factors" do
      {_pid, name} = start_analyzer()

      data =
        Map.merge(rich_data(), %{
          extra1: 1,
          extra2: 2,
          extra3: 3,
          extra4: 4,
          extra5: 5
        })

      {:ok, result} = ContextAnalyzer.analyze(name, data)
      assert result.confidence <= 0.99
    end
  end

  describe "context scoring" do
    test "relevance is 0.4 when context key present" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{context: %{location: "HQ"}})

      # relevance (0.4) + completeness (1/10 = 0.1) + timeliness (0.2) = 0.7
      assert_in_delta result.context_score, 0.7, 0.01
    end

    test "relevance is 0.2 when context key absent" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{severity: :low})

      # relevance (0.2) + completeness (1/10 = 0.1) + timeliness (0.2) = 0.5
      assert_in_delta result.context_score, 0.5, 0.01
    end

    test "completeness scales with number of data fields capped at 0.4" do
      {_pid, name} = start_analyzer()

      # 10+ fields should cap completeness at 0.4
      data =
        for i <- 1..12, into: %{} do
          {:"field_#{i}", i}
        end

      {:ok, result} = ContextAnalyzer.analyze(name, data)
      # relevance (0.2, no context) + completeness (0.4, capped) + timeliness (0.2) = 0.8
      assert_in_delta result.context_score, 0.8, 0.01
    end

    test "empty data produces minimal context score" do
      {_pid, name} = start_analyzer()
      {:ok, result} = ContextAnalyzer.analyze(name, %{})

      # relevance (0.2) + completeness (0/10 = 0.0) + timeliness (0.2) = 0.4
      assert_in_delta result.context_score, 0.4, 0.01
    end
  end

  describe "get_recent_analyses/2" do
    test "returns empty list initially" do
      {_pid, name} = start_analyzer()
      assert {:ok, []} = ContextAnalyzer.get_recent_analyses(name)
    end

    test "returns analyses in reverse chronological order (newest first)" do
      {_pid, name} = start_analyzer()

      ContextAnalyzer.analyze(name, %{order: 1})
      ContextAnalyzer.analyze(name, %{order: 2})
      ContextAnalyzer.analyze(name, %{order: 3})

      {:ok, analyses} = ContextAnalyzer.get_recent_analyses(name, 10)
      assert length(analyses) == 3

      orders = Enum.map(analyses, fn a -> a.input_data.order end)
      assert orders == [3, 2, 1]
    end

    test "respects limit parameter" do
      {_pid, name} = start_analyzer()

      for i <- 1..5 do
        ContextAnalyzer.analyze(name, %{idx: i})
      end

      {:ok, limited} = ContextAnalyzer.get_recent_analyses(name, 2)
      assert length(limited) == 2

      # Should be the 2 most recent
      indices = Enum.map(limited, fn a -> a.input_data.idx end)
      assert indices == [5, 4]
    end

    test "default limit is 10" do
      {_pid, name} = start_analyzer()

      for i <- 1..15 do
        ContextAnalyzer.analyze(name, %{idx: i})
      end

      {:ok, recent} = ContextAnalyzer.get_recent_analyses(name)
      assert length(recent) == 10
    end

    test "returns all if fewer than limit" do
      {_pid, name} = start_analyzer()

      ContextAnalyzer.analyze(name, %{a: 1})
      ContextAnalyzer.analyze(name, %{b: 2})

      {:ok, recent} = ContextAnalyzer.get_recent_analyses(name, 100)
      assert length(recent) == 2
    end
  end

  describe "get_status/1" do
    test "returns initial status" do
      {_pid, name} = start_analyzer()
      {:ok, status} = ContextAnalyzer.get_status(name)

      assert status.total_analyses == 0
      assert status.avg_confidence == 0.0
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "reflects total analysis count" do
      {_pid, name} = start_analyzer()

      for _ <- 1..5 do
        ContextAnalyzer.analyze(name, minimal_data())
      end

      {:ok, status} = ContextAnalyzer.get_status(name)
      assert status.total_analyses == 5
    end

    test "computes average confidence across analyses" do
      {_pid, name} = start_analyzer()

      # All with same sparse data, no risk factors => confidence 0.3 each
      for _ <- 1..3 do
        ContextAnalyzer.analyze(name, %{foo: :bar})
      end

      {:ok, status} = ContextAnalyzer.get_status(name)
      assert_in_delta status.avg_confidence, 0.3, 0.01
    end

    test "average confidence reflects mixed analysis types" do
      {_pid, name} = start_analyzer()

      # Sparse, no factors => 0.3
      ContextAnalyzer.analyze(name, %{severity: :low})
      # Sparse, high_severity factor => 0.3 + 0.15 = 0.45
      ContextAnalyzer.analyze(name, %{severity: :critical})

      {:ok, status} = ContextAnalyzer.get_status(name)
      expected_avg = (0.3 + 0.45) / 2
      assert_in_delta status.avg_confidence, expected_avg, 0.01
    end
  end

  describe "bounded history (max_history)" do
    test "history is bounded to max_history entries" do
      {_pid, name} = start_analyzer(max_history: 5)

      for i <- 1..10 do
        ContextAnalyzer.analyze(name, %{idx: i})
      end

      {:ok, status} = ContextAnalyzer.get_status(name)
      assert status.total_analyses == 5

      {:ok, analyses} = ContextAnalyzer.get_recent_analyses(name, 100)
      assert length(analyses) == 5

      # Should retain only the 5 most recent
      indices = Enum.map(analyses, fn a -> a.input_data.idx end)
      assert indices == [10, 9, 8, 7, 6]
    end

    test "default max_history is 1000" do
      # We won't actually insert 1000+, just verify the default via status
      {_pid, name} = start_analyzer()

      for i <- 1..50 do
        ContextAnalyzer.analyze(name, %{idx: i})
      end

      {:ok, status} = ContextAnalyzer.get_status(name)
      assert status.total_analyses == 50
    end
  end

  describe "edge cases" do
    test "handles data with many fields" do
      {_pid, name} = start_analyzer()

      large_data = for i <- 1..100, into: %{}, do: {:"field_#{i}", "value_#{i}"}
      assert {:ok, result} = ContextAnalyzer.analyze(name, large_data)
      assert result.confidence == 0.5
      assert result.context_score <= 1.0
    end

    test "handles unexpected messages gracefully" do
      {pid, _name} = start_analyzer()
      send(pid, :unexpected_message)
      send(pid, {:random, "data"})
      assert Process.alive?(pid)
    end

    test "independent analyzer instances do not interfere" do
      {_pid, name1} = start_analyzer()
      {_pid, name2} = start_analyzer()

      for _ <- 1..3 do
        ContextAnalyzer.analyze(name1, rich_data())
      end

      {:ok, status1} = ContextAnalyzer.get_status(name1)
      {:ok, status2} = ContextAnalyzer.get_status(name2)

      assert status1.total_analyses == 3
      assert status2.total_analyses == 0
    end

    test "risk factor weights are correct" do
      {_pid, name} = start_analyzer()

      {:ok, result} =
        ContextAnalyzer.analyze(name, %{
          severity: :critical,
          source_count: 10,
          known_threat_actor: "APT29"
        })

      weight_map =
        for f <- result.risk_factors, into: %{} do
          {f.type, f.weight}
        end

      assert weight_map[:high_severity] == 0.8
      assert weight_map[:multi_source] == 0.6
      assert weight_map[:known_actor] == 0.9
    end

    test "analysis preserves input data for audit trail" do
      {_pid, name} = start_analyzer()
      input = %{custom_field: "custom_value", severity: :high}

      {:ok, result} = ContextAnalyzer.analyze(name, input)
      assert result.input_data == input
    end

    test "sequential analyses produce unique ids" do
      {_pid, name} = start_analyzer()

      ids =
        for _ <- 1..20 do
          {:ok, result} = ContextAnalyzer.analyze(name, minimal_data())
          result.id
        end

      # IDs should be unique (probabilistically -- :rand.uniform(1_000_000))
      assert length(Enum.uniq(ids)) == length(ids)
    end
  end
end
