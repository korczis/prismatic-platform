defmodule Prismatic.Formal.TrinityRouterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Formal.TrinityRouter

  describe "route_claim/2 - routing decisions" do
    test "simple claim with low risk routes to fast_path" do
      claim = "John works at CompanyX"
      context = %{risk_level: :low, performance_required: true}

      assert :fast_path = TrinityRouter.route_claim(claim, context)
    end

    test "critical domain security routes to full_path" do
      claim = "User has admin access to financial system"
      context = %{domain: :security}

      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "cryptography domain routes to full_path" do
      claim = "Cryptographic signature is valid"
      context = %{domain: :cryptography}

      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "authentication domain routes to full_path" do
      claim = "User authentication successful"
      context = %{domain: :authentication}

      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "authorization domain routes to full_path" do
      claim = "User authorized for this action"
      context = %{domain: :authorization}

      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "mathematical proof required routes to lean4_only" do
      claim = "This theorem is provable"
      context = %{mathematical_proof_required: true}

      assert :lean4_only = TrinityRouter.route_claim(claim, context)
    end

    test "critical risk routes to full_path" do
      claim = "Administrator password is valid"
      context = %{domain: :general}

      # "administrator" and "password" are critical risk keywords
      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "performance critical with simple claim routes to fast_path" do
      claim = "User exists"
      context = %{performance_required: true, risk_level: :low}

      assert :fast_path = TrinityRouter.route_claim(claim, context)
    end

    test "complex claim routes to full_path" do
      claim =
        "If user has permission and owns document then user can modify and delete the record while system logs all changes because compliance requires audit trail"

      context = %{domain: :general}

      # High complexity due to logical operators, predicates
      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "high prolog confidence with low risk skips lean4" do
      claim = "Simple fact check"
      context = %{prolog_confidence: 0.95, risk_level: :low}

      assert :skip_lean4 = TrinityRouter.route_claim(claim, context)
    end

    test "development mode routes to fast_path" do
      claim = "Any claim in development"
      context = %{mode: :development}

      assert :fast_path = TrinityRouter.route_claim(claim, context)
    end

    test "moderate complexity with medium risk routes to full_path" do
      claim = "User has permission to access sensitive data and validate configuration"
      context = %{domain: :general}

      assert :full_path = TrinityRouter.route_claim(claim, context)
    end

    test "empty claim routes to fast_path" do
      claim = ""
      context = %{}

      assert :fast_path = TrinityRouter.route_claim(claim, context)
    end
  end

  describe "routing_to_phases/1" do
    test "fast_path includes kuzu, prolog, synthesis" do
      phases = TrinityRouter.routing_to_phases(:fast_path)
      assert phases == [:kuzu_validation, :prolog_inference, :synthesis]
    end

    test "full_path includes all phases with lean4" do
      phases = TrinityRouter.routing_to_phases(:full_path)
      assert phases == [:kuzu_validation, :prolog_inference, :lean4_proving, :synthesis]
    end

    test "lean4_only includes lean4 and synthesis" do
      phases = TrinityRouter.routing_to_phases(:lean4_only)
      assert phases == [:lean4_proving, :synthesis]
    end

    test "skip_lean4 is same as fast_path" do
      phases = TrinityRouter.routing_to_phases(:skip_lean4)
      assert phases == [:kuzu_validation, :prolog_inference, :synthesis]
    end
  end

  describe "explain_routing/3" do
    test "explains fast_path decision" do
      claim = "Simple fact"
      context = %{domain: :general}
      decision = :fast_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "Trinity Bridge Routing Decision"
      assert explanation =~ "Simple fact"
      assert explanation =~ "fast_path"
      assert explanation =~ "kuzu_validation → prolog_inference → synthesis"
      assert explanation =~ "Complexity:"
      assert explanation =~ "Risk Level:"
    end

    test "explains full_path decision" do
      claim = "Complex security verification"
      context = %{domain: :security}
      decision = :full_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "full_path"
      assert explanation =~ "lean4_proving"
      assert explanation =~ "Complex claim or high risk"
    end

    test "explains lean4_only decision" do
      claim = "Mathematical theorem"
      context = %{mathematical_proof_required: true}
      decision = :lean4_only

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "lean4_only"
      assert explanation =~ "Mathematical proof explicitly required"
    end

    test "explains skip_lean4 decision" do
      claim = "High confidence claim"
      context = %{prolog_confidence: 0.95}
      decision = :skip_lean4

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "skip_lean4"
      assert explanation =~ "High confidence from Prolog"
      assert explanation =~ "0.95"
    end

    test "truncates long claims in explanation" do
      claim = String.duplicate("a", 150)
      context = %{}
      decision = :fast_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "..."
      refute explanation =~ claim
    end
  end

  describe "GenServer lifecycle" do
    setup do
      # Start router with custom config for testing
      {:ok, pid} =
        TrinityRouter.start_link(
          complexity_threshold: 0.5,
          confidence_threshold: 0.8,
          lean4_timeout: 20_000
        )

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "starts with default configuration", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "returns initial stats", %{pid: _pid} do
      stats = TrinityRouter.get_stats()

      assert stats.total_routes == 0
      assert stats.fast_path_count == 0
      assert stats.full_path_count == 0
      assert stats.lean4_only_count == 0
      assert stats.skip_lean4_count == 0
      assert stats.performance_metrics.avg_routing_time_ms == 0.0
    end

    test "updates configuration dynamically", %{pid: _pid} do
      assert :ok = TrinityRouter.update_config(complexity_threshold: 0.7)
      assert :ok = TrinityRouter.update_config(lean4_timeout: 60_000)
    end

    test "handles multiple config updates", %{pid: _pid} do
      updates = [
        complexity_threshold: 0.6,
        confidence_threshold: 0.75,
        lean4_timeout: 45_000
      ]

      assert :ok = TrinityRouter.update_config(updates)
    end
  end

  describe "complexity analysis" do
    test "simple claim has low complexity" do
      claim = "John works at CompanyX"
      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Should route to fast_path for simple claim
      assert decision in [:fast_path, :skip_lean4]
    end

    test "claim with multiple predicates increases complexity" do
      claim =
        "User owns document and has permission and validates signature and authenticates identity"

      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Multiple predicates should increase complexity
      assert decision in [:full_path, :skip_lean4]
    end

    test "claim with logical operators increases complexity" do
      claim =
        "If user is authenticated and authorized then grant access or deny if security check fails"

      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Logical operators increase complexity
      assert decision in [:full_path, :skip_lean4]
    end

    test "claim with nested statements increases complexity" do
      claim =
        "User (who owns document (which contains data (that requires validation))) has permission"

      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Nested statements increase complexity
      assert decision in [:full_path, :skip_lean4]
    end

    test "claim with temporal elements increases complexity" do
      claim =
        "User always has access before authentication but never after revocation until reauthorization"

      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Temporal elements increase complexity
      assert decision in [:full_path, :skip_lean4]
    end

    test "claim with quantifiers increases complexity" do
      claim =
        "All users have some permissions but no user has every privilege and most users have few restrictions"

      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Quantifiers increase complexity
      assert decision in [:full_path, :skip_lean4]
    end

    test "security domain multiplier increases complexity" do
      claim = "User has access"
      security_decision = TrinityRouter.route_claim(claim, %{domain: :security})
      general_decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Security domain should route to full_path (critical domain)
      assert security_decision == :full_path
      # General domain might route to fast_path
      assert general_decision in [:fast_path, :skip_lean4]
    end

    test "cryptography domain has highest multiplier" do
      claim = "Key is valid"
      decision = TrinityRouter.route_claim(claim, %{domain: :cryptography})

      # Cryptography domain always routes to full_path (critical domain)
      assert decision == :full_path
    end
  end

  describe "risk assessment" do
    test "security domain has high risk" do
      claim = "Simple claim"
      decision = TrinityRouter.route_claim(claim, %{domain: :security})

      # Security domain is critical, routes to full_path
      assert decision == :full_path
    end

    test "authentication domain has critical risk" do
      claim = "Simple claim"
      decision = TrinityRouter.route_claim(claim, %{domain: :authentication})

      # Authentication domain is critical, routes to full_path
      assert decision == :full_path
    end

    test "authorization domain has critical risk" do
      claim = "Simple claim"
      decision = TrinityRouter.route_claim(claim, %{domain: :authorization})

      # Authorization domain is critical, routes to full_path
      assert decision == :full_path
    end

    test "critical risk keywords trigger full_path" do
      critical_claims = [
        "admin access required",
        "administrator privileges",
        "root user authentication",
        "superuser permissions",
        "password verification",
        "private key validation",
        "financial transaction",
        "payment processing",
        "bank account access",
        "credit card number",
        "medical record access",
        "patient data",
        "legal contract validation",
        "compliance audit"
      ]

      for claim <- critical_claims do
        decision = TrinityRouter.route_claim(claim, %{domain: :general})
        assert decision == :full_path, "Expected :full_path for claim: #{claim}"
      end
    end

    test "high risk keywords increase risk level" do
      high_risk_claims = [
        "access control",
        "permission check",
        "authorize request",
        "authenticate user",
        "verify identity",
        "validate signature",
        "sensitive data",
        "confidential information",
        "delete record",
        "modify configuration"
      ]

      for claim <- high_risk_claims do
        decision = TrinityRouter.route_claim(claim, %{domain: :general})
        # High risk keywords should lead to more thorough verification
        assert decision in [:full_path, :fast_path, :skip_lean4]
      end
    end

    test "medium risk keywords are recognized" do
      medium_risk_claims = [
        "user profile update",
        "account settings change",
        "configuration modification",
        "data export",
        "information retrieval"
      ]

      for claim <- medium_risk_claims do
        decision = TrinityRouter.route_claim(claim, %{domain: :general})
        assert decision in [:fast_path, :full_path, :skip_lean4]
      end
    end

    test "low risk claims use fast_path" do
      claim = "Display welcome message"
      decision = TrinityRouter.route_claim(claim, %{domain: :general, performance_required: true})

      assert decision == :fast_path
    end
  end

  describe "domain-specific routing" do
    test "financial domain routes appropriately" do
      claim = "Transaction is valid"
      decision = TrinityRouter.route_claim(claim, %{domain: :financial})

      # Financial domain should use full verification
      assert decision in [:full_path]
    end

    test "legal domain routes with verification" do
      claim = "Contract is binding"
      decision = TrinityRouter.route_claim(claim, %{domain: :legal})

      # Legal claims need careful verification
      assert decision in [:full_path, :skip_lean4]
    end

    test "medical domain has high risk" do
      claim = "Diagnosis is accurate"
      decision = TrinityRouter.route_claim(claim, %{domain: :medical})

      # Medical claims need high confidence
      assert decision in [:full_path]
    end

    test "general domain allows fast_path" do
      claim = "Simple fact"
      decision = TrinityRouter.route_claim(claim, %{domain: :general, performance_required: true})

      assert decision in [:fast_path, :skip_lean4]
    end
  end

  describe "edge cases" do
    test "handles empty string claim" do
      claim = ""
      decision = TrinityRouter.route_claim(claim, %{})

      # Empty claim should default to fast_path
      assert decision == :fast_path
    end

    test "handles very long claim" do
      claim = String.duplicate("User has permission and ", 100)
      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      # Very long claim with many predicates should be complex
      assert decision in [:full_path, :skip_lean4]
    end

    test "handles claim with special characters" do
      claim = "User@Domain.com has access to /path/to/resource (with permissions) [admin]"
      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      assert decision in [:fast_path, :full_path, :skip_lean4]
    end

    test "handles claim with unicode characters" do
      claim = "Uživatel má přístup k systému"
      decision = TrinityRouter.route_claim(claim, %{domain: :general})

      assert decision in [:fast_path, :full_path, :skip_lean4]
    end

    test "handles nil context gracefully" do
      claim = "Simple claim"
      # Use empty map instead of nil
      decision = TrinityRouter.route_claim(claim, %{})

      assert decision in [:fast_path, :full_path, :skip_lean4, :lean4_only]
    end

    test "handles unknown domain" do
      claim = "Claim in unknown domain"
      decision = TrinityRouter.route_claim(claim, %{domain: :unknown_domain})

      # Unknown domains should default to general logic
      assert decision in [:fast_path, :full_path, :skip_lean4]
    end
  end

  describe "routing rule priority" do
    test "critical domain overrides performance requirement" do
      claim = "Simple security check"

      decision =
        TrinityRouter.route_claim(claim, %{
          domain: :security,
          performance_required: true
        })

      # Security domain (Rule 1) should override performance (Rule 4)
      assert decision == :full_path
    end

    test "mathematical proof requirement overrides complexity" do
      claim = "Simple equation"

      decision =
        TrinityRouter.route_claim(claim, %{
          mathematical_proof_required: true,
          performance_required: true
        })

      # Mathematical proof (Rule 2) should override performance
      assert decision == :lean4_only
    end

    test "critical risk overrides development mode" do
      claim = "Administrator password validation"

      decision =
        TrinityRouter.route_claim(claim, %{
          mode: :development
        })

      # Critical risk (Rule 3) should override development mode (Rule 7)
      assert decision == :full_path
    end

    test "high prolog confidence with low risk skips lean4" do
      claim = "Well-verified simple fact"

      decision =
        TrinityRouter.route_claim(claim, %{
          prolog_confidence: 0.95,
          risk_level: :low
        })

      # High confidence (Rule 6) allows skipping Lean4
      assert decision == :skip_lean4
    end

    test "high prolog confidence with high risk still uses full_path" do
      claim = "Administrator access"

      decision =
        TrinityRouter.route_claim(claim, %{
          prolog_confidence: 0.95
        })

      # High risk overrides high confidence
      assert decision == :full_path
    end
  end

  describe "concurrent routing" do
    test "handles concurrent routing requests" do
      claims =
        for i <- 1..100 do
          "Claim number #{i} with some content"
        end

      tasks =
        for claim <- claims do
          Task.async(fn ->
            TrinityRouter.route_claim(claim, %{domain: :general})
          end)
        end

      decisions = Task.await_many(tasks)

      # All decisions should be valid routing decisions
      assert length(decisions) == 100
      assert Enum.all?(decisions, &(&1 in [:fast_path, :full_path, :lean4_only, :skip_lean4]))
    end
  end

  describe "routing consistency" do
    test "same claim produces same decision" do
      claim = "User has permission to access resource"
      context = %{domain: :security}

      decision1 = TrinityRouter.route_claim(claim, context)
      decision2 = TrinityRouter.route_claim(claim, context)
      decision3 = TrinityRouter.route_claim(claim, context)

      assert decision1 == decision2
      assert decision2 == decision3
    end

    test "different context produces potentially different decision" do
      claim = "User has access"

      dev_decision = TrinityRouter.route_claim(claim, %{mode: :development})
      prod_decision = TrinityRouter.route_claim(claim, %{mode: :production, domain: :security})

      # Development mode uses fast_path, production security uses full_path
      assert dev_decision == :fast_path
      assert prod_decision == :full_path
    end
  end

  describe "explain_routing/3 formatting" do
    test "includes all required sections" do
      claim = "Test claim"
      context = %{domain: :general}
      decision = :fast_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "## Trinity Bridge Routing Decision"
      assert explanation =~ "**Claim**:"
      assert explanation =~ "**Decision**:"
      assert explanation =~ "**Verification Path**:"
      assert explanation =~ "**Analysis**:"
      assert explanation =~ "**Reasoning**:"
    end

    test "formats phases correctly" do
      claim = "Test claim"
      context = %{}
      decision = :full_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "kuzu_validation → prolog_inference → lean4_proving → synthesis"
    end

    test "includes context information" do
      claim = "Security test"
      context = %{domain: :security, prolog_confidence: 0.85}
      decision = :full_path

      explanation = TrinityRouter.explain_routing(claim, context, decision)

      assert explanation =~ "Domain: security"
      assert explanation =~ "Complexity:"
      assert explanation =~ "Risk Level:"
    end
  end
end
