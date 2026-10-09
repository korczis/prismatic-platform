defmodule PrismaticOsintSocialMedia.PolicyEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.{
    AuthorizationContext,
    OperationRequest,
    PolicyDecision,
    PolicyEngine,
    RestrictedEngagement,
    RulesOfEngagement,
    TestFixtures
  }

  setup do
    {:ok, roe} =
      RulesOfEngagement.new(%{
        id: "ROE-2026-001",
        target_set: ["https://www.linkedin.com/in/*", "https://*.corp.internal/*", "10.0.0.0/8"],
        allowed_actions: [
          "social.observe.public",
          "social.observe.authenticated",
          "social.interact.comment",
          "security.bot_defense.assess"
        ],
        forbidden_actions: ["social.interact.message"]
      })

    {:ok, auth} =
      AuthorizationContext.new(
        TestFixtures.auth(%{
          id: "AUTH-GOV-2026-X",
          authority_type: :government_mandate,
          authority_reference: "MANDATE-REF-772",
          organization: "National Cyber Defense Agency",
          operator: "analyst-042",
          rules_of_engagement: roe,
          permitted_capabilities: [
            "social.observe.public",
            "social.observe.authenticated",
            "social.interact.comment",
            "security.bot_defense.assess"
          ],
          prohibited_capabilities: ["social.interact.message"]
        })
      )

    %{roe: roe, auth: auth}
  end

  describe "Policy Matrix Evaluation" do
    test "allows authorized observation within scope", %{auth: auth} do
      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.authenticated",
          action: "social.observe.authenticated",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Defensive threat intelligence",
          authorization_context: auth
        })

      assert {:allow, %PolicyDecision{allowed?: true}} = PolicyEngine.evaluate(req)
    end

    test "denies target outside declared RoE scope", %{auth: auth} do
      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.authenticated",
          action: "social.observe.authenticated",
          target: "https://unauthorized-external-site.com/profile",
          purpose: "Out of scope collection",
          authorization_context: auth
        })

      assert {:deny, %PolicyDecision{allowed?: false, violations: ["target_out_of_scope"]}} =
               PolicyEngine.evaluate(req)
    end

    test "denies explicitly forbidden action", %{auth: auth} do
      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.interact.message",
          action: "social.interact.message",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Direct messaging",
          authorization_context: auth
        })

      assert {:deny, %PolicyDecision{allowed?: false, violations: violations}} =
               PolicyEngine.evaluate(req)

      assert "prohibited_capability" in violations or "action_forbidden" in violations
    end

    test "denies expired authorization context", %{roe: roe} do
      past_time = DateTime.add(DateTime.utc_now(), -7200, :second)

      {:ok, expired_auth} =
        AuthorizationContext.new(
          TestFixtures.auth(%{
            id: "AUTH-EXPIRED",
            authority_type: :government_mandate,
            authority_reference: "REF-OLD",
            organization: "Audit Org",
            operator: "analyst-01",
            rules_of_engagement: roe,
            permitted_capabilities: ["social.observe.public"],
            valid_from: DateTime.add(past_time, -3600, :second),
            valid_until: past_time
          })
        )

      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.public",
          action: "social.observe.public",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Test expired",
          authorization_context: expired_auth
        })

      assert {:deny, %PolicyDecision{violations: ["authorization_expired"]}} =
               PolicyEngine.evaluate(req)
    end

    test "denies revoked authorization context", %{roe: roe} do
      {:ok, revoked_auth} =
        AuthorizationContext.new(
          TestFixtures.auth(%{
            id: "AUTH-REVOKED",
            authority_type: :government_mandate,
            authority_reference: "REF-REVOKED",
            organization: "Audit Org",
            operator: "analyst-01",
            rules_of_engagement: roe,
            permitted_capabilities: ["social.observe.public"],
            status: :revoked
          })
        )

      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.public",
          action: "social.observe.public",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Test revoked",
          authorization_context: revoked_auth
        })

      assert {:deny, %PolicyDecision{violations: ["authorization_revoked"]}} =
               PolicyEngine.evaluate(req)
    end

    test "denies when emergency stop is active", %{roe: roe} do
      # Built, not edited: an edited context fails its integrity MAC first.
      stopped_auth = auth_with(roe_with(roe, emergency_stop: true))

      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.public",
          action: "social.observe.public",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Test emergency stop",
          authorization_context: stopped_auth
        })

      assert {:deny, %PolicyDecision{violations: ["emergency_stop_active"]}} =
               PolicyEngine.evaluate(req)
    end

    test "requires approval for social write action without approval signature", %{auth: auth} do
      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.interact.comment",
          action: "social.interact.comment",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Publish public clarification notice",
          authorization_context: auth
        })

      assert {:require_approval,
              %PolicyDecision{verdict: :require_approval, required_approvers: approvers}} =
               PolicyEngine.evaluate(req)

      assert "engagement_lead" in approvers
    end

    test "denies dual-use security research without valid authority", %{roe: roe} do
      {:ok, public_auth} =
        AuthorizationContext.new(
          TestFixtures.auth(%{
            id: "AUTH-PUBLIC-ONLY",
            authority_type: :public_information_research,
            authority_reference: "PUB-001",
            organization: "Public Library",
            operator: "visitor",
            rules_of_engagement: roe,
            permitted_capabilities: ["security.bot_defense.assess"]
          })
        )

      {:ok, req} =
        OperationRequest.new(%{
          capability: "security.bot_defense.assess",
          action: "security.bot_defense.assess",
          target: "https://www.linkedin.com/in/target-user/",
          purpose: "Attempt bot defense scan with public authority",
          authorization_context: public_auth,
          environment: :production
        })

      assert {:deny, %PolicyDecision{violations: ["unauthorized_dual_use"]}} =
               PolicyEngine.evaluate(req)
    end
  end

  describe "permitted capabilities whitelist" do
    defp request_with_permitted(roe, permitted, target) do
      attrs = %{
        id: "AUTH-WL-#{System.unique_integer([:positive])}",
        authority_type: :government_mandate,
        authority_reference: "REF-WL",
        organization: "Org",
        operator: "analyst",
        rules_of_engagement: roe
      }

      attrs =
        if permitted == :default,
          do: attrs,
          else: Map.put(attrs, :permitted_capabilities, permitted)

      {:ok, auth} = AuthorizationContext.new(TestFixtures.auth(attrs))

      {:ok, req} =
        OperationRequest.new(%{
          capability: "social.observe.public",
          action: "social.observe.public",
          target: target,
          purpose: "Whitelist semantics",
          authorization_context: auth
        })

      req
    end

    test "an empty whitelist (the default) permits nothing", %{roe: roe} do
      for permitted <- [:default, []] do
        req = request_with_permitted(roe, permitted, "https://www.linkedin.com/in/target-user/")

        assert {:deny, %PolicyDecision{violations: ["capability_not_permitted"]}} =
                 PolicyEngine.evaluate(req)
      end
    end

    test "an explicit wildcard permits every capability", %{roe: roe} do
      req = request_with_permitted(roe, ["*"], "https://www.linkedin.com/in/target-user/")
      assert {:allow, %PolicyDecision{allowed?: true}} = PolicyEngine.evaluate(req)
    end

    test "a wildcard whitelist is not reported as a violation of a denied request", %{roe: roe} do
      req = request_with_permitted(roe, ["*"], "https://unauthorized-external-site.com/profile")

      # The verdict and the violation report must read the whitelist the same way.
      assert {:deny, %PolicyDecision{violations: ["target_out_of_scope"]}} =
               PolicyEngine.evaluate(req)
    end
  end

  ## Helpers for the governance cases below

  @profile "https://www.linkedin.com/in/target-user/"

  defp roe_with(%RulesOfEngagement{} = base, overrides) do
    {:ok, roe} =
      base
      |> Map.from_struct()
      |> Map.merge(Map.new(overrides))
      |> RulesOfEngagement.new()

    roe
  end

  defp auth_with(roe, overrides \\ []) do
    {:ok, auth} =
      %{
        id: "AUTH-#{System.unique_integer([:positive])}",
        authority_type: :government_mandate,
        authority_reference: "REF",
        organization: "Org",
        operator: "analyst-042",
        rules_of_engagement: roe,
        permitted_capabilities: ["*"]
      }
      |> TestFixtures.auth()
      |> Map.merge(Map.new(overrides))
      |> AuthorizationContext.new()

    auth
  end

  defp req(auth, overrides \\ []) do
    {:ok, req} =
      %{
        capability: "social.observe.public",
        action: "social.observe.public",
        target: @profile,
        purpose: "policy regression",
        authorization_context: auth
      }
      |> Map.merge(Map.new(overrides))
      |> OperationRequest.new()

    req
  end

  defp engagement(roe, overrides \\ []) do
    {:ok, eng} =
      %{
        id: "ENG-#{System.unique_integer([:positive])}",
        sponsor: "Sponsor",
        rules_of_engagement: roe,
        target_scope: ["https://www.linkedin.com/in/*"],
        # The fixture grants nothing; these cases start from "everything".
        capability_grants: ["*"]
      }
      |> TestFixtures.engagement()
      |> Map.merge(Map.new(overrides))
      |> RestrictedEngagement.new()

    eng
  end

  defp violations(request) do
    {_verdict, decision} = PolicyEngine.evaluate(request)
    decision.violations
  end

  describe "human approval gate cannot be satisfied by the caller" do
    test "an approval claimed in metadata does not lift the gate", %{auth: auth} do
      for metadata <- [
            %{approval: %{approved: true, approver: "supervisor-jane"}},
            %{approval: %{"approved" => true}},
            %{"approval" => %{"approved" => true, "approver" => "supervisor-jane"}},
            %{"approval" => %{approved: true}}
          ] do
        request =
          req(auth,
            capability: "social.interact.comment",
            action: "social.interact.comment",
            metadata: metadata
          )

        assert {:require_approval, %PolicyDecision{allowed?: false}} =
                 PolicyEngine.evaluate(request),
               "metadata #{inspect(metadata)} lifted the approval gate"
      end
    end

    test "a non-empty approval_chain does not lift the gate", %{roe: roe} do
      auth = auth_with(roe, approval_chain: [%{approver: "supervisor-jane", role: "supervisor"}])

      request =
        req(auth, capability: "social.interact.comment", action: "social.interact.comment")

      assert {:require_approval, _} = PolicyEngine.evaluate(request)
    end

    test "a high expected impact requires approval even for an observation", %{auth: auth} do
      assert {:require_approval, _} = PolicyEngine.evaluate(req(auth, expected_impact: :high))
    end
  end

  describe "lift_approval/2" do
    alias PrismaticOsintSocialMedia.ExecutionGrant

    defp comment_request(auth, grant) do
      req(auth,
        capability: "social.interact.comment",
        action: "social.interact.comment",
        operator_identity: "analyst-042",
        metadata: if(grant, do: %{execution_grant: grant}, else: %{})
      )
    end

    test "a signed approval grant from another person yields a sealed allow", %{auth: auth} do
      {:ok, grant} =
        ExecutionGrant.issue_approval(
          auth.id,
          "analyst-042",
          "social.interact.comment",
          @profile,
          %{},
          "supervisor-jane"
        )

      request = comment_request(auth, grant)
      {:require_approval, decision} = PolicyEngine.evaluate(request)

      assert {:ok, %PolicyDecision{verdict: :allow, allowed?: true} = allowed, ^grant} =
               PolicyEngine.lift_approval(decision, request)

      assert PolicyEngine.authentic?(allowed, request)
    end

    test "without a grant the approvers are reported", %{auth: auth} do
      request = comment_request(auth, nil)
      {:require_approval, decision} = PolicyEngine.evaluate(request)

      assert {:error, {:requires_approval, ["engagement_lead" | _]}} =
               PolicyEngine.lift_approval(decision, request)
    end

    test "a self-approved grant cannot be minted, and an unapproved one is refused", %{
      auth: auth
    } do
      # issue/6 refuses :approved_by, and issue_approval/7 refuses self-approval, so a
      # self-approved grant cannot reach the engine; the engine still refuses one.
      assert_raise ArgumentError, ~r/approved_by/, fn ->
        ExecutionGrant.issue(auth.id, "analyst-042", "social.interact.comment", @profile, %{},
          approved_by: "analyst-042"
        )
      end

      assert {:error, :self_approval} =
               ExecutionGrant.issue_approval(
                 auth.id,
                 "analyst-042",
                 "social.interact.comment",
                 @profile,
                 %{},
                 "analyst-042"
               )

      for {grant, reason} <- [
            {ExecutionGrant.issue(auth.id, "analyst-042", "social.interact.comment", @profile),
             :grant_not_approved}
          ] do
        request = comment_request(auth, grant)
        {:require_approval, decision} = PolicyEngine.evaluate(request)

        assert {:error, {:invalid_execution_grant, ^reason}} =
                 PolicyEngine.lift_approval(decision, request)
      end
    end

    test "a hand-built or foreign decision cannot be lifted", %{auth: auth} do
      request = comment_request(auth, nil)
      forged = PolicyDecision.require_approval(PolicyEngine.request_id(request), "x", [])

      assert {:error, :unsealed_policy_decision} = PolicyEngine.lift_approval(forged, request)

      {:allow, allowed} = PolicyEngine.evaluate(req(auth))
      assert {:error, :not_an_approval_decision} = PolicyEngine.lift_approval(allowed, request)
    end
  end

  describe "integrity" do
    test "an authorization context edited after construction is denied", %{auth: auth} do
      for {field, value} <- [
            target_scope: ["https://evil.example/*"],
            permitted_capabilities: ["*"],
            prohibited_capabilities: [],
            operator: "someone-else",
            status: :active,
            valid_until: DateTime.add(DateTime.utc_now(), 86_400 * 365, :second),
            rules_of_engagement: %{auth.rules_of_engagement | target_set: ["*"]}
          ] do
        tampered = Map.put(auth, field, value)

        # :status is already :active; the MAC must still hold for an unchanged value.
        expected =
          if Map.get(auth, field) == value,
            do: {:allow, []},
            else: {:deny, ["integrity_check_failed"]}

        # OperationRequest.new/1 refuses a tampered context, so the edit is made
        # on a built request: PolicyEngine must catch it on its own.
        {verdict, decision} =
          PolicyEngine.evaluate(%{req(auth) | authorization_context: tampered})

        assert {verdict, decision.violations} == expected,
               "tampering with #{field}: #{inspect({verdict, decision.violations})}"
      end
    end

    test "a tampered attached engagement is denied", %{roe: roe} do
      eng = engagement(roe, capability_grants: ["social.observe.authenticated"])
      tampered = %{eng | capability_grants: ["*"]}

      request = %{req(auth_with(roe), engagement: eng) | engagement: tampered}
      assert violations(request) == ["integrity_check_failed"]
    end

    test "an unknown authority type is denied even under a valid MAC", %{roe: roe} do
      auth = %{auth_with(roe) | authority_type: :self_declared}

      fields = auth |> Map.from_struct() |> Map.delete(:integrity_mac)
      {:ok, mac} = PrismaticOsintSocialMedia.NodeMac.sign(:authorization_context, fields)
      resealed = %{auth | integrity_mac: mac}

      assert "invalid_authority_type" in violations(req(resealed))
    end
  end

  describe "declared constraints are enforced" do
    test "the RoE time window", %{roe: roe} do
      now = DateTime.utc_now()
      past = {DateTime.add(now, -7200, :second), DateTime.add(now, -3600, :second)}
      current = {DateTime.add(now, -60, :second), DateTime.add(now, 3600, :second)}

      assert violations(req(auth_with(roe_with(roe, time_window: past)))) == [
               "outside_time_window"
             ]

      assert {:allow, _} =
               PolicyEngine.evaluate(req(auth_with(roe_with(roe, time_window: current))))
    end

    test "the authorization context's target_scope", %{roe: roe} do
      narrow = auth_with(roe, target_scope: ["https://www.linkedin.com/in/someone-else/"])
      assert violations(req(narrow)) == ["target_out_of_authorization_scope"]

      # An empty target_scope is refused at construction ...
      assert {:error, ["target_scope cannot be empty"]} =
               AuthorizationContext.new(
                 TestFixtures.auth(%{
                   id: "A",
                   authority_type: :government_mandate,
                   authority_reference: "R",
                   organization: "O",
                   operator: "Op",
                   rules_of_engagement: roe,
                   target_scope: []
                 })
               )

      # ... and one carrying a valid MAC anyway still admits nothing here.
      empty = %{auth_with(roe) | target_scope: []}
      fields = empty |> Map.from_struct() |> Map.delete(:integrity_mac)
      {:ok, mac} = PrismaticOsintSocialMedia.NodeMac.sign(:authorization_context, fields)

      assert violations(req(%{empty | integrity_mac: mac})) == [
               "target_out_of_authorization_scope"
             ]

      assert {:allow, _} = PolicyEngine.evaluate(req(auth_with(roe, target_scope: [@profile])))
    end

    test "an attached engagement's grants, denials, window, scope and id", %{roe: roe} do
      auth = auth_with(roe)
      now = DateTime.utc_now()

      cases = [
        {[capability_denials: ["social.observe.public"]], "engagement_capability_denied"},
        {[capability_grants: ["social.observe.authenticated"]],
         "engagement_capability_not_granted"},
        {[capability_grants: []], "engagement_capability_not_granted"},
        {[
           start_at: DateTime.add(now, 3600, :second),
           expires_at: DateTime.add(now, 7200, :second)
         ], "engagement_inactive"},
        {[status: :suspended], "engagement_inactive"},
        {[target_scope: ["https://other.example/*"]], "target_out_of_engagement_scope"}
      ]

      for {overrides, expected} <- cases do
        assert violations(req(auth, engagement: engagement(roe, overrides))) == [expected],
               "engagement #{inspect(overrides)}"
      end

      eng = engagement(roe)

      assert {:allow, _} =
               PolicyEngine.evaluate(req(auth, engagement: eng, engagement_id: eng.id))

      assert violations(req(auth, engagement: eng, engagement_id: "ENG-OTHER")) == [
               "engagement_mismatch"
             ]
    end

    test "constraints without a request field to check are denied, not ignored", %{roe: roe} do
      for {overrides, auth_overrides} <- [
            {[allowed_data: ["public"]], []},
            {[forbidden_data: ["credentials"]], []},
            {[account_scope: ["acct-1"]], []},
            {[infrastructure_scope: ["10.0.0.0/8"]], []},
            {[retention_days: 30], []},
            {[], [geographic_scope: ["CZ"]]}
          ] do
        auth = auth_with(roe_with(roe, overrides), auth_overrides)

        assert violations(req(auth)) == ["unenforceable_constraint"],
               "#{inspect(overrides ++ auth_overrides)} was not denied"
      end

      for overrides <- [[approved_identifiers: ["id-1"]], [approved_infrastructure: ["vpn-1"]]] do
        request = req(auth_with(roe), engagement: engagement(roe, overrides))
        assert violations(request) == ["unenforceable_constraint"]
      end
    end
  end

  describe "environment and authority" do
    test "an unknown environment is denied", %{auth: auth} do
      # new/1 rejects these; a struct edited after new/1 still meets the boundary.
      for env <- [:prod, "production", nil] do
        assert violations(%{req(auth) | environment: env}) == ["invalid_environment"],
               "environment #{inspect(env)}"
      end

      for env <- PolicyEngine.environments() do
        assert {:allow, _} = PolicyEngine.evaluate(req(auth, environment: env))
      end
    end

    test "owned-asset dual use is denied in production unless the RoE allows it", %{roe: roe} do
      dual = [
        capability: "security.content_moderation.assess",
        action: "security.content_moderation.assess"
      ]

      open_roe = roe_with(roe, allowed_actions: ["*"])
      owned = auth_with(open_roe, authority_type: :owned_asset)

      assert violations(req(owned, dual ++ [environment: :production])) == [
               "unauthorized_dual_use"
             ]

      assert {:allow, _} = PolicyEngine.evaluate(req(owned, dual ++ [environment: :staging]))

      prod_ok =
        auth_with(roe_with(open_roe, allow_production: true), authority_type: :owned_asset)

      assert {:allow, _} = PolicyEngine.evaluate(req(prod_ok, dual ++ [environment: :production]))
    end

    test "an allowed dual-use case", %{roe: roe} do
      auth = auth_with(roe_with(roe, allowed_actions: ["*"]))

      assert {:allow, %PolicyDecision{allowed?: true}} =
               PolicyEngine.evaluate(
                 req(auth,
                   capability: "research.adversarial.simulate",
                   action: "research.adversarial.simulate",
                   environment: :lab_fixture
                 )
               )
    end
  end

  describe "violation reporting" do
    test "a prohibited capability wins over a permitted one", %{roe: roe} do
      # "*" with a specific prohibition is a valid context ("everything but").
      wildcard =
        auth_with(roe,
          permitted_capabilities: ["*"],
          prohibited_capabilities: ["social.observe.public"]
        )

      # Naming one capability in both lists is refused at construction, so the
      # engine's own precedence is checked on a re-signed struct.
      literal = %{
        auth_with(roe)
        | permitted_capabilities: ["social.observe.public"],
          prohibited_capabilities: ["social.observe.public"]
      }

      fields = literal |> Map.from_struct() |> Map.delete(:integrity_mac)
      {:ok, mac} = PrismaticOsintSocialMedia.NodeMac.sign(:authorization_context, fields)

      for auth <- [wildcard, %{literal | integrity_mac: mac}] do
        assert {:deny, %PolicyDecision{violations: ["prohibited_capability"], reason: reason}} =
                 PolicyEngine.evaluate(req(auth))

        assert reason =~ "explicitly prohibited"
      end
    end

    test "every boundary crossed is reported, first one first", %{roe: roe} do
      auth =
        auth_with(roe,
          permitted_capabilities: [],
          prohibited_capabilities: ["social.interact.message"]
        )

      request = %{
        req(auth,
          capability: "social.interact.message",
          action: "social.interact.message",
          target: "https://elsewhere.example/"
        )
        | environment: :moon
      }

      assert {:deny, decision} = PolicyEngine.evaluate(request)
      assert decision.reason =~ "Unknown environment"

      assert decision.violations == [
               "invalid_environment",
               "prohibited_capability",
               "capability_not_permitted",
               "target_out_of_scope",
               "action_forbidden"
             ]
    end
  end

  describe "request shape" do
    test "a raw map is evaluated like the struct it builds", %{auth: auth} do
      assert {:allow, %PolicyDecision{allowed?: true}} =
               PolicyEngine.evaluate(%{
                 capability: "social.observe.public",
                 action: "social.observe.public",
                 target: @profile,
                 purpose: "raw map",
                 authorization_context: auth
               })
    end

    test "a malformed request is denied, not crashed on", %{auth: auth} do
      assert {:deny, %PolicyDecision{request_id: "req-invalid", violations: errors}} =
               PolicyEngine.evaluate(%{capability: "social.observe.public"})

      assert "authorization_context is required" in errors

      assert {:deny, %PolicyDecision{violations: ["Invalid request type"]}} =
               PolicyEngine.evaluate("not a request")

      hand_built = %OperationRequest{
        capability: "social.observe.public",
        action: "social.observe.public",
        target: @profile,
        purpose: "hand built",
        authorization_context: nil,
        requested_at: DateTime.utc_now()
      }

      assert {:deny, %PolicyDecision{violations: ["malformed operation request"]}} =
               PolicyEngine.evaluate(hand_built)

      assert {:deny, %PolicyDecision{violations: ["malformed operation request"]}} =
               PolicyEngine.evaluate(%{req(auth) | requested_at: nil})
    end

    test "a request edited outside the shared vocabularies is malformed", %{auth: auth} do
      # A string impact would otherwise skip the :high/:critical approval gate.
      for edit <- [
            expected_impact: "critical",
            expected_impact: :severe,
            data_classification: :top_secret,
            evidence_requirements: [:telepathy],
            evidence_requirements: :dom_capture,
            operator_identity: "",
            operator_identity: :root
          ] do
        request = struct!(req(auth), [edit])

        assert {:deny, %PolicyDecision{violations: ["malformed operation request"]}} =
                 PolicyEngine.evaluate(request),
               "#{inspect(edit)} was not refused"
      end
    end

    test "decisions are sealed and bound to the evaluated request", %{auth: auth} do
      request = req(auth)
      {:allow, decision} = PolicyEngine.evaluate(request)

      assert decision.request_id == PolicyEngine.request_id(request)
      assert PolicyEngine.authentic?(decision, request)
      refute PolicyEngine.authentic?(decision, %{request | target: "https://evil.example/"})
      refute PolicyEngine.authentic?(%{decision | constraints: %{}}, request)
    end
  end

  describe "telemetry" do
    def forward_telemetry(event, measurements, metadata, pid),
      do: send(pid, {:telemetry, event, measurements, metadata})

    test "every evaluation emits [:prismatic, :policy, :evaluation]", %{auth: auth} do
      handler = "policy-engine-test-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler,
          [:prismatic, :policy, :evaluation],
          &__MODULE__.forward_telemetry/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler) end)

      allowed = req(auth)
      allowed_id = PolicyEngine.request_id(allowed)
      PolicyEngine.evaluate(allowed)

      assert_receive {:telemetry, [:prismatic, :policy, :evaluation], %{duration: duration},
                      %{verdict: :allow, allowed: true, request_id: ^allowed_id}}

      assert is_integer(duration)

      denied = req(auth, target: "https://elsewhere.example/")
      denied_id = PolicyEngine.request_id(denied)
      PolicyEngine.evaluate(denied)

      assert_receive {:telemetry, [:prismatic, :policy, :evaluation], _,
                      %{verdict: :deny, allowed: false, request_id: ^denied_id}}
    end
  end

  describe "total exclusions" do
    test ~s(prohibited ["*"] names every capability as prohibited), %{roe: roe} do
      auth = auth_with(roe, permitted_capabilities: [], prohibited_capabilities: ["*"])
      assert ["prohibited_capability" | _] = violations(req(auth))
    end

    test ~s(engagement denials ["*"] deny every capability), %{roe: roe} do
      eng = engagement(roe, capability_grants: [], capability_denials: ["*"])

      assert ["engagement_capability_denied" | _] =
               violations(req(auth_with(roe), engagement: eng, engagement_id: eng.id))
    end
  end

  describe "hardening" do
    alias PrismaticOsintSocialMedia.{ExecutionGrant, NodeMac}

    defp approval_request(auth, grant) do
      req(auth,
        capability: "social.interact.comment",
        action: "social.interact.comment",
        operator_identity: "analyst-042",
        metadata: %{execution_grant: grant}
      )
    end

    defp approval_grant(auth, overrides \\ []) do
      o = Map.new(overrides)

      {:ok, grant} =
        ExecutionGrant.issue_approval(
          auth.id,
          "analyst-042",
          Map.get(o, :capability, "social.interact.comment"),
          Map.get(o, :target, @profile),
          Map.get(o, :params, %{}),
          "supervisor-jane",
          Map.get(o, :opts, [])
        )

      grant
    end

    defp lift(auth, grant) do
      request = approval_request(auth, grant)
      {:require_approval, decision} = PolicyEngine.evaluate(request)
      PolicyEngine.lift_approval(decision, request)
    end

    test "grants for another capability, target or parameters pass their real cause", %{
      auth: auth
    } do
      for {overrides, reason} <- [
            {[capability: "social.interact.post"], :grant_capability_mismatch},
            {[target: "https://www.linkedin.com/in/other/"], :grant_target_mismatch},
            {[params: %{extra: 1}], :grant_parameters_tampered}
          ] do
        assert {:error, {:invalid_execution_grant, ^reason}} =
                 lift(auth, approval_grant(auth, overrides))
      end
    end

    test "an expired grant or one with an invalid signature is refused", %{auth: auth} do
      tampered = %{approval_grant(auth) | signature: String.duplicate("0", 64)}

      assert {:error, {:invalid_execution_grant, :grant_signature_invalid}} =
               lift(auth, tampered)

      short = approval_grant(auth, opts: [ttl_seconds: 1])
      Process.sleep(1_100)
      assert {:error, {:invalid_execution_grant, :grant_expired}} = lift(auth, short)
    end

    test "a :critical expected impact requires approval", %{auth: auth} do
      assert {:require_approval, _} = PolicyEngine.evaluate(req(auth, expected_impact: :critical))
    end

    test "without a node key an evaluation is denied unsealed, not crashed", %{auth: auth} do
      request = req(auth)

      NodeMac.with_overrides([node_key: nil], fn ->
        assert {:deny, decision} = PolicyEngine.evaluate(request)
        assert decision.reason =~ "Cannot seal policy decision"
        assert decision.violations == ["integrity_check_failed"]
        assert decision.seal == nil
      end)
    end

    test "a malformed request still emits telemetry" do
      handler = "policy-engine-malformed-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler,
          [:prismatic, :policy, :evaluation],
          &__MODULE__.forward_telemetry/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler) end)
      PolicyEngine.evaluate(%{capability: "social.observe.public"})

      assert_receive {:telemetry, [:prismatic, :policy, :evaluation], %{duration: _},
                      %{verdict: :deny, allowed: false, request_id: "req-invalid"}}
    end
  end

  describe "request_id/1" do
    test "equal requests rebuilt, even with another DateTime precision, share an id", %{
      auth: auth
    } do
      at = ~U[2026-01-01 12:00:00Z]
      a = req(auth, requested_at: at)
      b = req(auth, requested_at: %{at | microsecond: {0, 6}})

      assert PolicyEngine.request_id(a) == PolicyEngine.request_id(b)
      assert PolicyEngine.request_id(a) == PolicyEngine.request_id(req(auth, requested_at: at))
    end

    test "changing any bound field changes the id", %{auth: auth, roe: roe} do
      base = req(auth, requested_at: ~U[2026-01-01 12:00:00Z])
      other_auth = auth_with(roe, id: "AUTH-OTHER")

      for changed <- [
            %{base | target: "https://www.linkedin.com/in/other/"},
            %{base | capability: "social.observe.authenticated"},
            %{base | action: "x"},
            %{base | purpose: "other"},
            %{base | environment: :production},
            %{base | expected_impact: :high},
            %{base | data_classification: :restricted},
            %{base | evidence_requirements: [:dom_capture]},
            %{base | operator_identity: "someone-else"},
            %{base | engagement_id: "ENG-X"},
            %{base | metadata: %{k: 1}},
            %{base | requested_at: ~U[2026-01-01 12:00:01Z]},
            %{base | authorization_context: other_auth}
          ] do
        refute PolicyEngine.request_id(changed) == PolicyEngine.request_id(base), inspect(changed)
      end
    end
  end
end
