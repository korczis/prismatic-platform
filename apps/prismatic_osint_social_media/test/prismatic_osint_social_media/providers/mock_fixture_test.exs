defmodule PrismaticOsintSocialMedia.Providers.MockFixtureTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintSocialMedia.{
    AuthorizationContext,
    ExecutionGrant,
    OperationRequest,
    PolicyDecision,
    PolicyEngine,
    Providers.MockFixture,
    RulesOfEngagement,
    TestFixtures
  }

  @capability "social.observe.public"

  setup do
    {:ok, roe} =
      RulesOfEngagement.new(%{
        id: "R",
        target_set: ["https://test.local", "https://mock.test/**"],
        allowed_actions: ["*"]
      })

    {:ok, auth} =
      AuthorizationContext.new(
        TestFixtures.auth(%{
          id: "A",
          authority_type: :public_information_research,
          authority_reference: "R",
          organization: "O",
          operator: "Op",
          rules_of_engagement: roe,
          permitted_capabilities: [
            @capability,
            "social.search",
            "social.interact.post",
            "social.interact.report"
          ]
        })
      )

    req = request(auth, "https://test.local")
    {:allow, decision} = PolicyEngine.evaluate(req)
    %{auth: auth, req: req, decision: decision}
  end

  defp request(auth, target, capability \\ @capability, metadata \\ %{}) do
    {:ok, req} =
      OperationRequest.new(%{
        capability: capability,
        action: capability,
        target: target,
        purpose: "Test",
        authorization_context: auth,
        metadata: metadata
      })

    req
  end

  # An approval-gated capability reaches :allow only through a signed approval.
  defp approved(auth, capability, target \\ "https://test.local") do
    {:ok, grant} =
      ExecutionGrant.issue_approval(auth.id, "Op", capability, target, %{}, "lead")

    req = request(auth, target, capability, %{execution_grant: grant})
    {:require_approval, pending} = PolicyEngine.evaluate(req)
    {:ok, allowed, _grant} = PolicyEngine.lift_approval(pending, req)
    {req, allowed}
  end

  test "observe, publish and report act on the engine's decision for this request", %{
    req: req,
    decision: decision
  } do
    assert {:ok, [obs]} = MockFixture.observe(req, decision)
    assert obs.provider == "mock_fixture"
  end

  test "publish and report act on a lifted approval for their own capability", %{auth: auth} do
    {post, post_ok} = approved(auth, "social.interact.post")
    {report, report_ok} = approved(auth, "social.interact.report")

    assert {:ok, %{status: :published}} = MockFixture.publish(%{data: 1}, post, post_ok)
    assert {:ok, %{status: :report_submitted}} = MockFixture.report(%{data: 1}, report, report_ok)
  end

  describe "capability binding" do
    test "each operation refuses a request for another operation's capability", %{
      auth: auth,
      req: observe_req,
      decision: observe_ok
    } do
      {post, post_ok} = approved(auth, "social.interact.post")

      assert {:error, {:capability_mismatch, :publish, @capability}} =
               MockFixture.publish(%{}, observe_req, observe_ok)

      assert {:error, {:capability_mismatch, :report, @capability}} =
               MockFixture.report(%{}, observe_req, observe_ok)

      assert {:error, {:capability_mismatch, :search, @capability}} =
               MockFixture.search("q", observe_req, observe_ok)

      assert {:error, {:capability_mismatch, :observe, "social.interact.post"}} =
               MockFixture.observe(post, post_ok)

      assert {:error, {:capability_mismatch, :report, "social.interact.post"}} =
               MockFixture.report(%{}, post, post_ok)
    end

    test "every mapped capability exists in the taxonomy" do
      for {_op, caps} <- MockFixture.operation_capabilities(), cap <- caps do
        assert PrismaticOsintSocialMedia.CapabilityTaxonomy.valid?(cap), cap
      end
    end
  end

  describe "decision binding" do
    test "a hand-built allow decision is refused", %{req: req} do
      forged = PolicyDecision.allow(PolicyEngine.request_id(req), "OK")

      for result <- [
            MockFixture.observe(req, forged),
            MockFixture.publish(%{}, req, forged),
            MockFixture.report(%{}, req, forged),
            MockFixture.search("q", req, forged)
          ] do
        assert result == {:error, :unauthenticated_policy_decision}
      end
    end

    test "an allow decision for another request is refused", %{auth: auth, decision: decision} do
      other = request(auth, "https://test.local", "social.search")

      assert {:error, :unauthenticated_policy_decision} = MockFixture.observe(other, decision)

      assert {:error, :unauthenticated_policy_decision} =
               MockFixture.search("q", other, decision)
    end

    test "a denied decision edited into an allow is refused", %{auth: auth} do
      req = request(auth, "https://elsewhere.example/")
      assert {:deny, denied} = PolicyEngine.evaluate(req)

      edited = %{denied | verdict: :allow, allowed?: true}
      assert {:error, :unauthenticated_policy_decision} = MockFixture.observe(req, edited)
    end

    test "an authentic denied decision is a policy denial", %{auth: auth} do
      req = request(auth, "https://elsewhere.example/")
      assert {:deny, %PolicyDecision{reason: reason} = denied} = PolicyEngine.evaluate(req)

      assert {:error, {:policy_denied, ^reason}} = MockFixture.observe(req, denied)

      for {op, cap} <- [
            publish: "social.interact.post",
            report: "social.interact.report",
            search: "social.search"
          ] do
        other = request(auth, "https://elsewhere.example/", cap)
        assert {:deny, %PolicyDecision{reason: why} = no} = PolicyEngine.evaluate(other)

        result =
          case op do
            :search -> MockFixture.search("q", other, no)
            _ -> apply(MockFixture, op, [%{}, other, no])
          end

        assert {:error, {:policy_denied, ^why}} = result
      end
    end
  end

  describe "search/4" do
    test "searches the target the policy engine evaluated", %{auth: auth} do
      query = "a b&x=1"
      req = request(auth, MockFixture.search_url(query), "social.search")
      assert {:allow, decision} = PolicyEngine.evaluate(req)

      assert {:ok, [obs]} = MockFixture.search(query, req, decision)
      assert obs.canonical_url == req.target
    end

    test "does not substitute its own target for the evaluated one", %{auth: auth} do
      # The decision allows the search for "q"; a search for "other" must not run.
      req = request(auth, MockFixture.search_url("q"), "social.search")
      {:allow, decision} = PolicyEngine.evaluate(req)
      expected = MockFixture.search_url("other")

      assert {:error, {:search_target_mismatch, ^expected}} =
               MockFixture.search("other", req, decision)
    end

    test "the fixture result names the query", %{auth: auth} do
      req = request(auth, MockFixture.search_url("needle 42"), "social.search")
      {:allow, decision} = PolicyEngine.evaluate(req)

      assert {:ok, [obs]} = MockFixture.search("needle 42", req, decision)
      assert obs.evidence.raw_content =~ ~s("needle 42")
    end

    test "the query is URI-encoded" do
      assert MockFixture.search_url("a b&x=1") == "https://mock.test/search?q=a+b%26x%3D1"
    end
  end

  describe "fail closed" do
    test "a non-binary search query is an error, not a crash", %{req: req, decision: decision} do
      for bad <- [nil, 42, :q, ["q"]] do
        assert {:error, :invalid_search_query} = MockFixture.search(bad, req, decision)
      end
    end

    test "without the audit ledger, no operation reports success", %{
      auth: auth,
      req: req,
      decision: decision
    } do
      {post, post_ok} = approved(auth, "social.interact.post")
      {report, report_ok} = approved(auth, "social.interact.report")
      supervisor = PrismaticOsintSocialMedia.Supervisor
      ledger = PrismaticOsintSocialMedia.AuditLedger
      :ok = Supervisor.terminate_child(supervisor, ledger)

      try do
        assert {:error, {:audit_failed, {:ledger_unavailable, _}}} =
                 MockFixture.observe(req, decision)

        assert {:error, {:audit_failed, {:ledger_unavailable, _}}} =
                 MockFixture.publish(%{d: 1}, post, post_ok)

        assert {:error, {:audit_failed, {:ledger_unavailable, _}}} =
                 MockFixture.report(%{d: 1}, report, report_ok)
      after
        {:ok, _pid} = Supervisor.restart_child(supervisor, ledger)
      end
    end
  end
end
