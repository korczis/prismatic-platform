defmodule PrismaticIntelligenceFusion.TrinityGateVerifierTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion.TrinityGateVerifier

  @moduletag :unit

  # Build test fusion states for verification tests
  defp build_complete_fusion_state(overrides \\ %{}) do
    session_id = Ecto.UUID.generate()
    now = DateTime.utc_now()

    base_state = %{
      session_id: session_id,
      entity: %{type: :company, identifier: "Test Company s.r.o."},
      status: :complete,
      osint_results: %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [%{type: :company_registration, confidence: 0.9}],
          metadata: %{session_id: session_id}
        },
        Ecto.UUID.generate() => %{
          tool: "czech-justice",
          findings: [%{type: :court_records, confidence: 0.85}],
          metadata: %{session_id: session_id}
        }
      },
      dd_entity_id: Ecto.UUID.generate(),
      academy_cases: ["osint-case-1", "dd-case-2"],
      evidence_chain: [
        %{
          timestamp: DateTime.add(now, -300, :second),
          phase: :initializing,
          action: :session_started,
          data: %{}
        },
        %{
          timestamp: DateTime.add(now, -200, :second),
          phase: :osint_running,
          action: :osint_phase_started,
          data: %{}
        },
        %{
          timestamp: DateTime.add(now, -100, :second),
          phase: :dd_processing,
          action: :dd_phase_started,
          data: %{}
        }
      ],
      started_at: DateTime.add(now, -400, :second),
      updated_at: now,
      metadata: %{}
    }

    Map.merge(base_state, overrides)
  end

  describe "TrinityGateVerifier" do
    test "starts successfully" do
      assert Process.whereis(TrinityGateVerifier) != nil
    end

    test "get_statistics/0 returns statistics map" do
      assert {:ok, stats} = TrinityGateVerifier.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :verifications_total)
      assert Map.has_key?(stats, :verifications_passed)
      assert Map.has_key?(stats, :verifications_failed)
      assert Map.has_key?(stats, :pass_rate_pct)
      assert Map.has_key?(stats, :claims_verified)
    end

    test "verify/3 passes for complete valid session at standard level" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      assert {:ok, result} = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert result.status == :passed
      assert result.session_id == session_id
      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert is_list(result.violations)
      assert is_map(result.details)
    end

    test "verify/3 passes with high confidence for well-sourced session" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      assert {:ok, result} = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert result.confidence >= 0.5
    end

    test "verify/3 returns violation for empty OSINT results at strict level" do
      session_id = Ecto.UUID.generate()

      fusion_state =
        build_complete_fusion_state(%{
          session_id: session_id,
          osint_results: %{}
        })

      assert {:error, result} = TrinityGateVerifier.verify(session_id, fusion_state, :strict)
      assert result.status == :failed
      assert result.violations != []
    end

    test "verify/3 passes incomplete session at permissive level" do
      session_id = Ecto.UUID.generate()

      fusion_state =
        build_complete_fusion_state(%{
          session_id: session_id,
          status: :osint_running,
          osint_results: %{}
        })

      assert {:ok, _result} = TrinityGateVerifier.verify(session_id, fusion_state, :permissive)
    end

    test "verify/3 includes graph layer details" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      assert {:ok, result} = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert Map.has_key?(result.details, :graph_layer)
      assert Map.has_key?(result.details, :rule_layer)
      assert Map.has_key?(result.details, :logic_layer)
    end

    test "verify/3 includes evidence chain length in details" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      assert {:ok, result} = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert result.details.evidence_chain_length == length(fusion_state.evidence_chain)
    end

    test "verify/3 includes OSINT source count in details" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      assert {:ok, result} = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert result.details.osint_sources == map_size(fusion_state.osint_results)
    end

    test "verify/3 completes within 100ms" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})

      start = System.monotonic_time(:millisecond)
      TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 100, "Trinity Gate verification took #{elapsed}ms (limit: 100ms)"
    end

    test "verify_claim/2 passes valid claim at permissive level" do
      claim = %{
        type: :company_registration,
        value: "Company is registered",
        confidence: 0.85,
        source: "czech-ares",
        timestamp: DateTime.utc_now()
      }

      assert {:ok, verified_claim} = TrinityGateVerifier.verify_claim(claim, :permissive)
      assert verified_claim.verified == true
      assert is_struct(verified_claim.verified_at, DateTime)
    end

    test "verify_claim/2 verifies high confidence claim at standard level" do
      claim = %{
        type: :legal_status,
        value: "Active entity",
        confidence: 0.92,
        source: "czech-justice",
        timestamp: DateTime.utc_now()
      }

      assert {:ok, verified_claim} = TrinityGateVerifier.verify_claim(claim, :standard)
      assert verified_claim.verified == true
    end

    test "verify_claim/2 adds warnings for missing source" do
      claim = %{
        type: :observation,
        value: "Observed data point",
        confidence: 0.75,
        timestamp: DateTime.utc_now()
      }

      assert {:ok, verified_claim} = TrinityGateVerifier.verify_claim(claim, :permissive)
      assert is_list(verified_claim.warnings)
      # Should warn about missing source
      assert Enum.any?(verified_claim.warnings, fn w -> w.type == :claim_missing_source end)
    end

    test "verify_claim/2 adds warnings for stale claim" do
      old_timestamp = DateTime.add(DateTime.utc_now(), -7200, :second)

      claim = %{
        type: :financial_data,
        value: "Balance sheet data",
        confidence: 0.8,
        source: "financial-api",
        timestamp: old_timestamp
      }

      assert {:ok, verified_claim} = TrinityGateVerifier.verify_claim(claim, :permissive)
      assert Enum.any?(verified_claim.warnings, fn w -> w.type == :stale_claim end)
    end

    test "verify/3 increments verification statistics" do
      {:ok, initial_stats} = TrinityGateVerifier.get_statistics()

      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(%{session_id: session_id})
      TrinityGateVerifier.verify(session_id, fusion_state, :standard)

      {:ok, after_stats} = TrinityGateVerifier.get_statistics()
      assert after_stats.verifications_total > initial_stats.verifications_total
    end

    test "verify/3 detects inconsistent entity data" do
      session_id = Ecto.UUID.generate()

      fusion_state =
        build_complete_fusion_state(%{
          session_id: session_id,
          entity: %{type: nil, identifier: nil}
        })

      result = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      # Should either fail or have violations about entity consistency
      case result do
        {:error, error_result} ->
          assert error_result.status == :failed

        {:ok, ok_result} ->
          assert Enum.any?(ok_result.violations, fn v -> v.type == :inconsistent_entity end)
      end
    end

    test "pass rate is calculated correctly" do
      # Perform several verifications with known outcomes
      passing_session = Ecto.UUID.generate()
      passing_state = build_complete_fusion_state(%{session_id: passing_session})

      {:ok, _} = TrinityGateVerifier.verify(passing_session, passing_state, :standard)

      {:ok, stats} = TrinityGateVerifier.get_statistics()
      assert is_float(stats.pass_rate_pct)
      assert stats.pass_rate_pct >= 0.0
      assert stats.pass_rate_pct <= 100.0
    end

    test "health_check returns healthy status" do
      pid =
        case Process.whereis(TrinityGateVerifier) do
          nil ->
            {:ok, p} = TrinityGateVerifier.start_link([])
            p

          p ->
            p
        end

      assert {:ok, health} = GenServer.call(pid, :health_check, 5_000)
      assert health.status == :healthy
      assert is_integer(health.uptime_seconds)
    end
  end
end
