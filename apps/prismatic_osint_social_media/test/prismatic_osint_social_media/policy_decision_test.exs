defmodule PrismaticOsintSocialMedia.PolicyDecisionTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.{
    AuthorizationContext,
    NodeMac,
    OperationRequest,
    PolicyDecision,
    PolicyEngine,
    RulesOfEngagement,
    TestFixtures
  }

  describe "constructors build unsealed decisions" do
    test "allow/4" do
      d = PolicyDecision.allow("req-1", "ok", %{rate: 1}, [:dom_capture])

      assert %PolicyDecision{verdict: :allow, allowed?: true, reason: "ok", request_id: "req-1"} =
               d

      assert d.constraints == %{rate: 1}
      assert d.evidence_obligations == [:dom_capture]
      assert d.violations == [] and d.required_approvers == [] and d.escalation_tier == nil
      assert %DateTime{} = d.evaluated_at
      assert d.seal == nil

      assert PolicyDecision.allow("r", "ok").evidence_obligations == [:dom_capture, :sha256_hash]
      assert PolicyDecision.allow("r", "ok").constraints == %{}
    end

    test "require_approval/4" do
      d = PolicyDecision.require_approval("req-2", "gate", ["lead"], %{c: 1})

      assert %PolicyDecision{verdict: :require_approval, allowed?: false} = d
      assert d.required_approvers == ["lead"]
      assert d.constraints == %{c: 1}
      assert d.evidence_obligations == [:full_audit_log, :signed_approval]
      assert d.seal == nil
      assert PolicyDecision.require_approval("r", "g", []).constraints == %{}
    end

    test "require_escalation/3" do
      d = PolicyDecision.require_escalation("req-3", "tier", :a6)

      assert %PolicyDecision{verdict: :require_escalation, allowed?: false} = d
      assert d.escalation_tier == :a6
      assert d.violations == [] and d.seal == nil
    end

    test "deny/3" do
      d = PolicyDecision.deny("req-4", "no", ["scope_violation"])

      assert %PolicyDecision{verdict: :deny, allowed?: false, violations: ["scope_violation"]} = d
      assert d.seal == nil
      assert PolicyDecision.deny("r", "no").violations == []
    end
  end

  describe "seal round trip (PolicyEngine.authentic?/2)" do
    setup do
      {:ok, roe} = RulesOfEngagement.new(%{id: "R", target_set: ["*"], allowed_actions: ["*"]})

      {:ok, auth} =
        AuthorizationContext.new(
          TestFixtures.auth(%{
            id: "A",
            authority_type: :public_information_research,
            authority_reference: "REF",
            organization: "O",
            operator: "Op",
            rules_of_engagement: roe,
            permitted_capabilities: ["social.observe.public"]
          })
        )

      req = fn target ->
        {:ok, r} =
          OperationRequest.new(%{
            capability: "social.observe.public",
            action: "social.observe.public",
            target: target,
            purpose: "test",
            authorization_context: auth
          })

        r
      end

      a = req.("https://a.example/")
      {:allow, decision} = PolicyEngine.evaluate(a)
      %{req: a, other: req.("https://b.example/"), decision: decision}
    end

    test "an evaluated decision is sealed and authentic for its request", %{
      req: req,
      decision: d
    } do
      assert is_binary(d.seal) and d.request_id == PolicyEngine.request_id(req)
      assert PolicyEngine.authentic?(d, req)
    end

    test "every tamper is refused", %{req: req, other: other, decision: d} do
      tampered = [
        %{d | seal: nil},
        %{d | seal: String.duplicate("0", 64)},
        %{d | request_id: PolicyEngine.request_id(other)},
        %{d | verdict: :deny},
        %{d | allowed?: false},
        %{d | reason: "edited"},
        %{d | constraints: %{}},
        %{d | evidence_obligations: []},
        %{d | violations: ["x"]},
        %{d | required_approvers: ["x"]},
        %{d | evaluated_at: DateTime.add(d.evaluated_at, 1, :second)},
        PolicyDecision.allow(d.request_id, d.reason, d.constraints, d.evidence_obligations)
      ]

      for t <- tampered, do: refute(PolicyEngine.authentic?(t, req), inspect(t))

      refute PolicyEngine.authentic?(d, other)
      refute PolicyEngine.authentic?(d, %{req | target: "https://b.example/"})
      refute PolicyEngine.authentic?(Map.from_struct(d), req)
      refute PolicyEngine.authentic?(d, Map.from_struct(req))
    end

    test "a decision sealed under another key is refused", %{req: req, decision: d} do
      fields = d |> Map.from_struct() |> Map.delete(:seal)

      {:ok, foreign} =
        NodeMac.with_overrides([node_key: :crypto.strong_rand_bytes(32)], fn ->
          NodeMac.sign(:policy_decision, fields)
        end)

      refute PolicyEngine.authentic?(%{d | seal: foreign}, req)
    end
  end
end
