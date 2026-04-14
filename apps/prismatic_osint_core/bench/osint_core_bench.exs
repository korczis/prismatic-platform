# OSINT Core Benchmarks
#
# Comprehensive benchmark suite for PrismaticOsintCore following 3NL approach.
# Run with: mix run bench/osint_core_bench.exs
#
# 3NL Layers:
# - L1 (Logic): Pure function benchmarks, data structure operations
# - L2 (Neural): Pattern matching, evidence processing
# - L3 (Linguistic): DSL parsing, query formatting

defmodule OsintCoreBench do
  @moduledoc """
  Benchee benchmark suite for PrismaticOsintCore.

  Covers:
  1. Query parsing and DSL operations
  2. Result formatting and serialization
  3. Finding generation and validation
  4. Risk assessment calculations
  5. Adapter coordination patterns
  6. Hypothesis management
  7. Trinity Gate evaluation
  8. Rate limiter operations
  9. Evidence processing
  10. Type conversions and utilities
  """

  # ===========================================================================
  # Test Data Generators
  # ===========================================================================

  defp generate_findings(count) do
    1..count
    |> Enum.map(fn i ->
      %PrismaticOsintCore.Schemas.Finding{
        id: Ecto.UUID.generate(),
        title: "Finding #{i}: Security Issue Detected",
        snippet:
          "Detailed description of the security finding discovered during investigation #{i}. " <>
            "This includes technical details, affected systems, and potential impact assessment.",
        category:
          Enum.random([
            :identity,
            :legal,
            :financial,
            :reputation,
            :technical,
            :relationships,
            :activity
          ]),
        source_type:
          Enum.random([:registry, :news, :social, :tech_analysis, :court, :financial_records]),
        source_ref: "https://source.example.com/finding/#{i}",
        risk_level: Enum.random([:low, :medium, :high, :critical]),
        confidence: :rand.uniform() |> Float.round(2),
        metadata: %{
          investigation_id: "inv-#{i}",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          tags: ["security", "compliance", "audit-#{rem(i, 5)}"]
        },
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_hypothesis(type, subject, opts \\ []) do
    PrismaticOsintCore.Hypothesis.new(
      type,
      subject,
      Keyword.merge(
        [
          tenant_id: "tenant-001",
          case_id: "case-#{:rand.uniform(1000)}",
          predicate: "exists?(#{subject})?",
          description: "Test hypothesis for #{subject}",
          ttl_days: 7,
          metadata: %{source: "benchmark", priority: :high}
        ],
        opts
      )
    )
  end

  defp generate_evidence(count, hypothesis_id) do
    1..count
    |> Enum.map(fn i ->
      %PrismaticOsintCore.Hypothesis.Evidence{
        id: "ev-#{:erlang.phash2({hypothesis_id, i})}",
        hypothesis_id: hypothesis_id,
        tool_name: Enum.random(["dig", "nmap", "curl", "whois", "nslookup"]),
        raw_output: "Raw output from tool execution #{i}. Contains technical data.",
        parse_status: Enum.random([:raw, :parsed, :failed]),
        supports: Enum.random([true, false, nil]),
        predicate: "exists?(target)?",
        # Keep low trust per weak signal philosophy
        trust: :rand.uniform() * 0.5,
        metadata: %{
          signal_type: Enum.random([:tool_output, :api_response, :tool_unavailable]),
          execution_time_ms: :rand.uniform(5000),
          retry_count: :rand.uniform(3) - 1
        },
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_conflicts(count, hypothesis_id) do
    1..count
    |> Enum.map(fn i ->
      %PrismaticOsintCore.Hypothesis.Conflict{
        id: "cf-#{:erlang.phash2({hypothesis_id, i})}",
        hypothesis_id: hypothesis_id,
        evidence_a_id: "ev-a-#{i}",
        evidence_b_id: "ev-b-#{i}",
        conflict_type: Enum.random([:contradiction, :temporal, :source_disagreement]),
        description: "Conflict between evidence sources #{i}",
        resolution_status: Enum.random([:active, :resolved, :escalated]),
        metadata: %{severity: Enum.random([:low, :medium, :high])},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_query_string(complexity) do
    base = "domain#example.com"

    case complexity do
      :simple ->
        base

      :medium ->
        "H{id=H-001,type=existence,subject=#{base}}"

      :complex ->
        """
        H{id=H-001,type=existence,subject=#{base}}:
          resolves(#{base})?
          "Is this domain alive now?"
          @tenant=t1,case=c42,ttl=7d
          #tags=security,compliance
          ^priority=high
        """
    end
  end

  # ===========================================================================
  # Suite 1: Query Parsing Benchmarks
  # ===========================================================================

  def run_query_parsing_benchmarks do
    IO.puts("\n=== Suite 1: Query Parsing Benchmarks ===\n")

    simple_query = generate_query_string(:simple)
    medium_query = generate_query_string(:medium)
    complex_query = generate_query_string(:complex)

    # Sample queries for batch processing
    batch_queries = 1..100 |> Enum.map(fn i -> "domain#example#{i}.com" end)

    Benchee.run(
      %{
        "prismatic_osint_core/QueryParser.parse/simple_subject" => fn ->
          simple_query
          |> String.split("#")
          |> List.to_tuple()
        end,
        "prismatic_osint_core/QueryParser.parse/hypothesis_dsl_regex" => fn ->
          Regex.named_captures(
            ~r/H\{id=(?<id>[^,]+),type=(?<type>[^,]+),subject=(?<subject>[^}]+)\}/,
            medium_query
          )
        end,
        "prismatic_osint_core/QueryParser.parse/complex_hypothesis" => fn ->
          complex_query
          |> String.split("\n")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
          |> Enum.map(fn line ->
            cond do
              String.starts_with?(line, "H{") -> {:header, line}
              String.starts_with?(line, "@") -> {:metadata, line}
              String.starts_with?(line, "#") -> {:tags, line}
              String.starts_with?(line, "^") -> {:priority, line}
              String.contains?(line, "?") -> {:predicate, line}
              true -> {:description, line}
            end
          end)
        end,
        "prismatic_osint_core/QueryParser.validate/subject_format" => fn ->
          Regex.match?(~r/^[a-z]+#[\w.-]+$/, simple_query)
        end,
        "prismatic_osint_core/QueryParser.extract/entity_type" => fn ->
          [type | _] = String.split(simple_query, "#")
          String.to_existing_atom(type)
        end,
        "prismatic_osint_core/QueryParser.parse/batch_subjects" => fn ->
          Enum.map(batch_queries, fn q ->
            [type, value] = String.split(q, "#")
            {type, value}
          end)
        end,
        "prismatic_osint_core/QueryParser.normalize/query_string" => fn ->
          complex_query
          |> String.downcase()
          |> String.replace(~r/\s+/, " ")
          |> String.trim()
        end,
        "prismatic_osint_core/QueryParser.tokenize/dsl_line" => fn ->
          medium_query
          |> String.graphemes()
          |> Enum.reduce({[], []}, fn char, {tokens, current} ->
            case char do
              c when c in ["{", "}", ",", "="] ->
                token = current |> Enum.reverse() |> Enum.join()
                {[char, token | tokens], []}

              _ ->
                {tokens, [char | current]}
            end
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 2: Result Formatting Benchmarks
  # ===========================================================================

  def run_result_formatting_benchmarks do
    IO.puts("\n=== Suite 2: Result Formatting Benchmarks ===\n")

    small_findings = generate_findings(10)
    medium_findings = generate_findings(100)
    large_findings = generate_findings(1000)

    Benchee.run(
      %{
        "prismatic_osint_core/Finding.to_map/single" => fn ->
          finding = List.first(small_findings)
          PrismaticOsintCore.Schemas.Finding.to_map(finding)
        end,
        "prismatic_osint_core/Finding.to_map/batch_10" => fn ->
          Enum.map(small_findings, &PrismaticOsintCore.Schemas.Finding.to_map/1)
        end,
        "prismatic_osint_core/Finding.to_map/batch_100" => fn ->
          Enum.map(medium_findings, &PrismaticOsintCore.Schemas.Finding.to_map/1)
        end,
        "prismatic_osint_core/Finding.to_map/batch_1000" => fn ->
          Enum.map(large_findings, &PrismaticOsintCore.Schemas.Finding.to_map/1)
        end,
        "prismatic_osint_core/Finding.encode/json_single" => fn ->
          finding = List.first(small_findings)
          Jason.encode!(PrismaticOsintCore.Schemas.Finding.to_map(finding))
        end,
        "prismatic_osint_core/Finding.encode/json_batch_100" => fn ->
          medium_findings
          |> Enum.map(&PrismaticOsintCore.Schemas.Finding.to_map/1)
          |> Jason.encode!()
        end,
        "prismatic_osint_core/Finding.group/by_category" => fn ->
          Enum.group_by(medium_findings, & &1.category)
        end,
        "prismatic_osint_core/Finding.group/by_risk" => fn ->
          Enum.group_by(medium_findings, & &1.risk_level)
        end,
        "prismatic_osint_core/Finding.sort/by_confidence" => fn ->
          Enum.sort_by(medium_findings, & &1.confidence, :desc)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 3: Finding Generation Benchmarks
  # ===========================================================================

  def run_finding_generation_benchmarks do
    IO.puts("\n=== Suite 3: Finding Generation Benchmarks ===\n")

    base_attrs = [
      title: "Test Finding",
      category: :legal,
      risk_level: :medium,
      confidence: 0.85
    ]

    full_attrs =
      base_attrs ++
        [
          snippet: "Detailed finding information with technical details",
          source_type: :registry,
          source_ref: "https://source.example.com/ref/123",
          metadata: %{key: "value", nested: %{data: [1, 2, 3]}}
        ]

    Benchee.run(
      %{
        "prismatic_osint_core/Finding.new/minimal" => fn ->
          PrismaticOsintCore.Schemas.Finding.new(base_attrs)
        end,
        "prismatic_osint_core/Finding.new/full" => fn ->
          PrismaticOsintCore.Schemas.Finding.new(full_attrs)
        end,
        "prismatic_osint_core/Finding.new/batch_100" => fn ->
          1..100
          |> Enum.map(fn i ->
            PrismaticOsintCore.Schemas.Finding.new(
              title: "Finding #{i}",
              category: :legal,
              risk_level: :medium,
              confidence: :rand.uniform()
            )
          end)
        end,
        "prismatic_osint_core/UUID.generate/single" => fn ->
          Ecto.UUID.generate()
        end,
        "prismatic_osint_core/UUID.generate/batch_1000" => fn ->
          1..1000 |> Enum.map(fn _ -> Ecto.UUID.generate() end)
        end,
        "prismatic_osint_core/Finding.valid/single" => fn ->
          finding = PrismaticOsintCore.Schemas.Finding.new(base_attrs)
          PrismaticOsintCore.Schemas.Finding.valid?(finding)
        end,
        "prismatic_osint_core/Finding.valid/batch_100" => fn ->
          findings = generate_findings(100)
          Enum.all?(findings, &PrismaticOsintCore.Schemas.Finding.valid?/1)
        end,
        "prismatic_osint_core/Finding.risk_badge_color/lookup" => fn ->
          [:low, :medium, :high, :critical]
          |> Enum.map(&PrismaticOsintCore.Schemas.Finding.risk_badge_color/1)
        end,
        "prismatic_osint_core/Finding.category_label/lookup" => fn ->
          [:identity, :legal, :financial, :reputation, :technical, :relationships, :activity]
          |> Enum.map(&PrismaticOsintCore.Schemas.Finding.category_label/1)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 4: Risk Assessment Benchmarks
  # ===========================================================================

  def run_risk_assessment_benchmarks do
    IO.puts("\n=== Suite 4: Risk Assessment Benchmarks ===\n")

    low_risk_findings =
      1..10
      |> Enum.map(fn i ->
        PrismaticOsintCore.Schemas.Finding.new(
          title: "Low Risk #{i}",
          category: :identity,
          risk_level: :low,
          confidence: 0.9 + :rand.uniform() * 0.1
        )
      end)

    mixed_risk_findings =
      1..100
      |> Enum.map(fn i ->
        PrismaticOsintCore.Schemas.Finding.new(
          title: "Mixed Risk #{i}",
          category: Enum.random([:legal, :financial, :technical]),
          risk_level: Enum.random([:low, :medium, :high, :critical]),
          confidence: :rand.uniform()
        )
      end)

    Benchee.run(
      %{
        "prismatic_osint_core/RiskAssessment.calculate/weighted_score" => fn ->
          mixed_risk_findings
          |> Enum.map(fn f ->
            weight =
              case f.risk_level do
                :critical -> 1.0
                :high -> 0.75
                :medium -> 0.5
                :low -> 0.25
              end

            weight * f.confidence
          end)
          |> Enum.sum()
          |> Kernel./(length(mixed_risk_findings))
        end,
        "prismatic_osint_core/RiskAssessment.aggregate/by_category" => fn ->
          mixed_risk_findings
          |> Enum.group_by(& &1.category)
          |> Enum.map(fn {cat, findings} ->
            avg_risk =
              findings
              |> Enum.map(& &1.confidence)
              |> then(fn confs -> Enum.sum(confs) / length(confs) end)

            {cat, avg_risk}
          end)
          |> Map.new()
        end,
        "prismatic_osint_core/RiskAssessment.filter/critical_findings" => fn ->
          Enum.filter(mixed_risk_findings, &(&1.risk_level == :critical))
        end,
        "prismatic_osint_core/RiskAssessment.distribution/by_level" => fn ->
          Enum.frequencies_by(mixed_risk_findings, & &1.risk_level)
        end,
        "prismatic_osint_core/RiskAssessment.filter/confidence_threshold" => fn ->
          Enum.filter(mixed_risk_findings, &(&1.confidence >= 0.8))
        end,
        "prismatic_osint_core/RiskAssessment.calculate/combined" => fn ->
          findings = mixed_risk_findings

          critical_count = Enum.count(findings, &(&1.risk_level == :critical))
          high_count = Enum.count(findings, &(&1.risk_level == :high))
          avg_confidence = Enum.sum(Enum.map(findings, & &1.confidence)) / length(findings)

          %{
            overall_risk:
              cond do
                critical_count > 0 -> :critical
                high_count > 5 -> :high
                high_count > 0 -> :medium
                true -> :low
              end,
            critical_findings: critical_count,
            high_findings: high_count,
            avg_confidence: Float.round(avg_confidence, 2),
            total_findings: length(findings)
          }
        end,
        "prismatic_osint_core/RiskAssessment.rank/by_priority" => fn ->
          mixed_risk_findings
          |> Enum.sort_by(fn f ->
            risk_weight =
              case f.risk_level do
                :critical -> 4
                :high -> 3
                :medium -> 2
                :low -> 1
              end

            {-risk_weight, -f.confidence}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 5: Adapter Coordination Benchmarks
  # ===========================================================================

  def run_adapter_coordination_benchmarks do
    IO.puts("\n=== Suite 5: Adapter Coordination Benchmarks ===\n")

    # Simulated adapter responses
    adapter_results = %{
      adapter_a: {:ok, generate_findings(10)},
      adapter_b: {:ok, generate_findings(15)},
      adapter_c: {:ok, generate_findings(8)},
      adapter_d: {:error, :timeout},
      adapter_e: {:ok, generate_findings(12)}
    }

    adapters = [:adapter_a, :adapter_b, :adapter_c, :adapter_d, :adapter_e]

    Benchee.run(
      %{
        "prismatic_osint_core/AdapterCoordinator.filter/successful" => fn ->
          adapter_results
          |> Enum.filter(fn {_, result} -> match?({:ok, _}, result) end)
          |> Map.new()
        end,
        "prismatic_osint_core/AdapterCoordinator.merge/findings" => fn ->
          adapter_results
          |> Enum.flat_map(fn
            {_, {:ok, findings}} -> findings
            _ -> []
          end)
        end,
        "prismatic_osint_core/AdapterCoordinator.deduplicate/by_id" => fn ->
          adapter_results
          |> Enum.flat_map(fn
            {_, {:ok, findings}} -> findings
            _ -> []
          end)
          |> Enum.uniq_by(& &1.id)
        end,
        "prismatic_osint_core/AdapterCoordinator.status/summary" => fn ->
          adapter_results
          |> Enum.map(fn
            {adapter, {:ok, findings}} -> {adapter, :success, length(findings)}
            {adapter, {:error, reason}} -> {adapter, :error, reason}
          end)
        end,
        "prismatic_osint_core/AdapterCoordinator.execute/parallel_simulation" => fn ->
          adapters
          |> Task.async_stream(
            fn adapter ->
              # Simulate variable adapter response times
              Process.sleep(1)
              {adapter, Map.get(adapter_results, adapter)}
            end, max_concurrency: 5, timeout: 1000)
          |> Enum.map(fn {:ok, result} -> result end)
        end,
        "prismatic_osint_core/AdapterCoordinator.order/by_priority" => fn ->
          priority_map = %{
            adapter_a: 1,
            adapter_b: 2,
            adapter_c: 3,
            adapter_d: 4,
            adapter_e: 5
          }

          adapters
          |> Enum.sort_by(&Map.get(priority_map, &1))
        end,
        "prismatic_osint_core/AdapterCoordinator.aggregate/metrics" => fn ->
          adapter_results
          |> Enum.reduce(%{total: 0, success: 0, error: 0, findings: 0}, fn
            {_, {:ok, findings}}, acc ->
              %{
                acc
                | total: acc.total + 1,
                  success: acc.success + 1,
                  findings: acc.findings + length(findings)
              }

            {_, {:error, _}}, acc ->
              %{acc | total: acc.total + 1, error: acc.error + 1}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 6: Hypothesis Management Benchmarks
  # ===========================================================================

  def run_hypothesis_management_benchmarks do
    IO.puts("\n=== Suite 6: Hypothesis Management Benchmarks ===\n")

    existence_hypothesis = generate_hypothesis(:existence, "domain#example.com")
    identity_hypothesis = generate_hypothesis(:identity, "person#john.doe")
    relation_hypothesis = generate_hypothesis(:relation, "org#company-a->company-b")

    batch_hypotheses =
      [:existence, :identity, :relation, :control, :behavior, :risk]
      |> Enum.with_index()
      |> Enum.map(fn {type, i} ->
        generate_hypothesis(type, "target-#{i}#value")
      end)

    Benchee.run(
      %{
        "prismatic_osint_core/Hypothesis.new/existence" => fn ->
          PrismaticOsintCore.Hypothesis.new(
            :existence,
            "domain#test.com",
            tenant_id: "t1",
            case_id: "c1",
            predicate: "resolves(domain#test.com)?",
            ttl_days: 7
          )
        end,
        "prismatic_osint_core/Hypothesis.new/all_types" => fn ->
          [:existence, :identity, :relation, :control, :behavior, :risk]
          |> Enum.map(fn type ->
            PrismaticOsintCore.Hypothesis.new(
              type,
              "subject#value",
              tenant_id: "t1",
              case_id: "c1"
            )
          end)
        end,
        "prismatic_osint_core/Hypothesis.transition/valid" => fn ->
          PrismaticOsintCore.Hypothesis.transition(existence_hypothesis, :investigating)
        end,
        "prismatic_osint_core/Hypothesis.add_evidence/single" => fn ->
          PrismaticOsintCore.Hypothesis.add_evidence(existence_hypothesis)
        end,
        "prismatic_osint_core/Hypothesis.add_conflict/single" => fn ->
          PrismaticOsintCore.Hypothesis.add_conflict(existence_hypothesis)
        end,
        "prismatic_osint_core/Hypothesis.update_trust/single" => fn ->
          PrismaticOsintCore.Hypothesis.update_trust(existence_hypothesis, 0.35)
        end,
        "prismatic_osint_core/Hypothesis.expired/batch_check" => fn ->
          batch_hypotheses
          |> Enum.map(&PrismaticOsintCore.Hypothesis.expired?/1)
        end,
        "prismatic_osint_core/Hypothesis.batch/operations" => fn ->
          batch_hypotheses
          |> Enum.map(fn h ->
            h
            |> PrismaticOsintCore.Hypothesis.add_evidence()
            |> PrismaticOsintCore.Hypothesis.update_trust(0.25)
          end)
        end,
        "prismatic_osint_core/Hypothesis.filter/by_state" => fn ->
          batch_hypotheses
          |> Enum.filter(&(&1.state == :seeded))
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 7: Trinity Gate Evaluation Benchmarks
  # ===========================================================================

  def run_trinity_gate_benchmarks do
    IO.puts("\n=== Suite 7: Trinity Gate Evaluation Benchmarks ===\n")

    hypothesis = generate_hypothesis(:existence, "domain#example.com")

    no_evidence_context = %{
      hypothesis: hypothesis,
      evidence: [],
      conflicts: []
    }

    small_evidence_context = %{
      hypothesis: hypothesis,
      evidence: generate_evidence(5, hypothesis.id),
      conflicts: []
    }

    large_evidence_context = %{
      hypothesis: hypothesis,
      evidence: generate_evidence(50, hypothesis.id),
      conflicts: generate_conflicts(10, hypothesis.id)
    }

    conflicting_context = %{
      hypothesis: hypothesis,
      evidence: generate_evidence(10, hypothesis.id),
      conflicts: generate_conflicts(5, hypothesis.id)
    }

    Benchee.run(
      %{
        "prismatic_osint_core/TrinityGate.evaluate/no_evidence" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate(no_evidence_context)
        end,
        "prismatic_osint_core/TrinityGate.evaluate/small_evidence" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate(small_evidence_context)
        end,
        "prismatic_osint_core/TrinityGate.evaluate/large_evidence" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate(large_evidence_context)
        end,
        "prismatic_osint_core/TrinityGate.evaluate/with_conflicts" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate(conflicting_context)
        end,
        "prismatic_osint_core/TrinityGate.evaluate_kuzu/layer_only" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate_kuzu(
            hypothesis,
            small_evidence_context.evidence,
            []
          )
        end,
        "prismatic_osint_core/TrinityGate.evaluate_prolog/layer_only" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate_prolog(
            hypothesis,
            small_evidence_context.evidence,
            []
          )
        end,
        "prismatic_osint_core/TrinityGate.evaluate_lean/layer_only" => fn ->
          PrismaticOsintCore.Trinity.Gate.evaluate_lean(
            hypothesis,
            small_evidence_context.evidence,
            []
          )
        end,
        "prismatic_osint_core/TrinityGate.evaluate/batch_hypothesis" => fn ->
          hypotheses =
            1..10
            |> Enum.map(fn i ->
              generate_hypothesis(:existence, "domain#test#{i}.com")
            end)

          Enum.map(hypotheses, fn h ->
            context = %{
              hypothesis: h,
              evidence: generate_evidence(3, h.id),
              conflicts: []
            }

            PrismaticOsintCore.Trinity.Gate.evaluate(context)
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 8: Rate Limiter Benchmarks
  # ===========================================================================

  def run_rate_limiter_benchmarks do
    IO.puts("\n=== Suite 8: Rate Limiter Benchmarks ===\n")

    # Note: These benchmarks test the rate limiter interface patterns
    # The actual rate limiter is a GenServer and may not be started

    sources = [
      "czech_ares",
      "linkedin",
      "google_dorks",
      "breach_check",
      "default"
    ]

    Benchee.run(
      %{
        "prismatic_osint_core/RateLimiter.check/pattern" => fn ->
          # Pattern for checking rate limits without actual GenServer
          source = Enum.random(sources)
          config = %{max_tokens: 10, refill_rate: 2, refill_interval: 1000}

          current_tokens = :rand.uniform(10)

          if current_tokens > 0 do
            :ok
          else
            {:error, :rate_limited}
          end
        end,
        "prismatic_osint_core/RateLimiter.calculate/token_bucket" => fn ->
          max_tokens = 10
          refill_rate = 2
          last_refill = System.monotonic_time(:millisecond) - 500

          elapsed = System.monotonic_time(:millisecond) - last_refill
          tokens_to_add = div(elapsed, 1000) * refill_rate
          current = 5
          min(max_tokens, current + tokens_to_add)
        end,
        "prismatic_osint_core/RateLimiter.lookup/config" => fn ->
          configs = %{
            "czech_ares" => %{max_tokens: 10, refill_rate: 2},
            "linkedin" => %{max_tokens: 5, refill_rate: 1},
            "default" => %{max_tokens: 10, refill_rate: 2}
          }

          source = Enum.random(sources)
          Map.get(configs, source, Map.get(configs, "default"))
        end,
        "prismatic_osint_core/RateLimiter.check/batch_simulation" => fn ->
          sources
          |> Enum.map(fn source ->
            tokens = :rand.uniform(10)
            {source, if(tokens > 0, do: :ok, else: :rate_limited)}
          end)
        end,
        "prismatic_osint_core/RateLimiter.calculate/wait_time" => fn ->
          current_tokens = 0
          refill_rate = 2
          refill_interval = 1000

          tokens_needed = 1 - current_tokens
          refills_needed = ceil(tokens_needed / refill_rate)
          refills_needed * refill_interval
        end,
        "prismatic_osint_core/RateLimiter.aggregate/metrics" => fn ->
          sources
          |> Enum.map(fn source ->
            %{
              source: source,
              current_tokens: :rand.uniform(10),
              total_requests: :rand.uniform(1000),
              rate_limited_count: :rand.uniform(50)
            }
          end)
          |> Enum.reduce(%{total_requests: 0, rate_limited: 0}, fn metrics, acc ->
            %{
              total_requests: acc.total_requests + metrics.total_requests,
              rate_limited: acc.rate_limited + metrics.rate_limited_count
            }
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 9: Evidence Processing Benchmarks
  # ===========================================================================

  def run_evidence_processing_benchmarks do
    IO.puts("\n=== Suite 9: Evidence Processing Benchmarks ===\n")

    hypothesis = generate_hypothesis(:existence, "domain#example.com")
    small_evidence = generate_evidence(10, hypothesis.id)
    large_evidence = generate_evidence(100, hypothesis.id)

    Benchee.run(
      %{
        "prismatic_osint_core/Evidence.filter/parsed" => fn ->
          Enum.filter(large_evidence, &(&1.parse_status == :parsed))
        end,
        "prismatic_osint_core/Evidence.count/supporting" => fn ->
          Enum.count(large_evidence, &(&1.supports == true))
        end,
        "prismatic_osint_core/Evidence.count/refuting" => fn ->
          Enum.count(large_evidence, &(&1.supports == false))
        end,
        "prismatic_osint_core/Evidence.calculate/avg_trust" => fn ->
          trusts = Enum.map(large_evidence, & &1.trust)
          Enum.sum(trusts) / length(trusts)
        end,
        "prismatic_osint_core/Evidence.group/by_tool" => fn ->
          Enum.group_by(large_evidence, & &1.tool_name)
        end,
        "prismatic_osint_core/Evidence.group/by_status" => fn ->
          Enum.group_by(large_evidence, & &1.parse_status)
        end,
        "prismatic_osint_core/Evidence.filter/high_trust" => fn ->
          Enum.filter(large_evidence, &(&1.trust > 0.3))
        end,
        "prismatic_osint_core/Evidence.sort/by_timeline" => fn ->
          Enum.sort_by(large_evidence, & &1.created_at, DateTime)
        end,
        "prismatic_osint_core/Evidence.aggregate/stats" => fn ->
          large_evidence
          |> Enum.reduce(
            %{
              total: 0,
              parsed: 0,
              supporting: 0,
              refuting: 0,
              neutral: 0,
              avg_trust: 0.0
            },
            fn ev, acc ->
              %{
                total: acc.total + 1,
                parsed: acc.parsed + if(ev.parse_status == :parsed, do: 1, else: 0),
                supporting: acc.supporting + if(ev.supports == true, do: 1, else: 0),
                refuting: acc.refuting + if(ev.supports == false, do: 1, else: 0),
                neutral: acc.neutral + if(ev.supports == nil, do: 1, else: 0),
                avg_trust: acc.avg_trust + ev.trust
              }
            end
          )
          |> then(fn acc ->
            %{acc | avg_trust: acc.avg_trust / acc.total}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Suite 10: Type Conversions and Utilities
  # ===========================================================================

  def run_type_conversion_benchmarks do
    IO.puts("\n=== Suite 10: Type Conversions and Utilities ===\n")

    sample_finding =
      PrismaticOsintCore.Schemas.Finding.new(
        title: "Test Finding",
        category: :legal,
        risk_level: :high,
        confidence: 0.95,
        snippet: "Detailed technical information about the finding.",
        source_type: :registry,
        metadata: %{key: "value", list: [1, 2, 3]}
      )

    datetime = DateTime.utc_now()

    categories = [
      :identity,
      :legal,
      :financial,
      :reputation,
      :technical,
      :relationships,
      :activity
    ]

    risk_levels = [:low, :medium, :high, :critical]

    Benchee.run(
      %{
        "prismatic_osint_core/TypeConversion.atom/to_string" => fn ->
          categories |> Enum.map(&to_string/1)
        end,
        "prismatic_osint_core/TypeConversion.string/to_atom" => fn ->
          ["identity", "legal", "financial"]
          |> Enum.map(&String.to_existing_atom/1)
        end,
        "prismatic_osint_core/TypeConversion.datetime/truncate" => fn ->
          DateTime.truncate(datetime, :second)
        end,
        "prismatic_osint_core/TypeConversion.datetime/to_iso8601" => fn ->
          DateTime.to_iso8601(datetime)
        end,
        "prismatic_osint_core/TypeConversion.iso8601/to_datetime" => fn ->
          DateTime.from_iso8601("2025-01-15T10:30:00Z")
        end,
        "prismatic_osint_core/TypeConversion.map/to_keyword_list" => fn ->
          %{key: "value", another: 123, nested: %{a: 1}}
          |> Map.to_list()
        end,
        "prismatic_osint_core/TypeConversion.keyword_list/to_map" => fn ->
          [key: "value", another: 123]
          |> Enum.into(%{})
        end,
        "prismatic_osint_core/TypeConversion.struct/to_map" => fn ->
          Map.from_struct(sample_finding)
        end,
        "prismatic_osint_core/TypeConversion.map/deep_merge" => fn ->
          Map.merge(
            %{a: 1, b: %{c: 2, d: 3}},
            %{b: %{d: 4, e: 5}, f: 6},
            fn _k, v1, v2 ->
              if is_map(v1) and is_map(v2), do: Map.merge(v1, v2), else: v2
            end
          )
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # ===========================================================================
  # Main Entry Point
  # ===========================================================================

  def run_all do
    IO.puts("""

    ============================================================
    PRISMATIC OSINT CORE - COMPREHENSIVE BENCHMARK SUITE
    3NL Approach: Logic | Neural | Linguistic
    ============================================================
    """)

    run_query_parsing_benchmarks()
    run_result_formatting_benchmarks()
    run_finding_generation_benchmarks()
    run_risk_assessment_benchmarks()
    run_adapter_coordination_benchmarks()
    run_hypothesis_management_benchmarks()
    run_trinity_gate_benchmarks()
    run_rate_limiter_benchmarks()
    run_evidence_processing_benchmarks()
    run_type_conversion_benchmarks()

    IO.puts("""

    ============================================================
    BENCHMARK COMPLETE
    ============================================================
    """)
  end
end

# Run all benchmarks
OsintCoreBench.run_all()
