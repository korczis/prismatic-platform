defmodule PrismaticOsintSocialMedia.OperationRequestTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.{
    AuthorizationContext,
    OperationRequest,
    PolicyEngine,
    RequestVocabulary,
    RestrictedEngagement,
    RulesOfEngagement
  }

  test "creates operation request" do
    {:ok, roe} = RulesOfEngagement.new(%{id: "R", target_set: ["*"], allowed_actions: ["*"]})

    {:ok, auth} =
      AuthorizationContext.new(
        PrismaticOsintSocialMedia.TestFixtures.auth(%{
          id: "A",
          authority_type: :public_information_research,
          authority_reference: "R",
          organization: "O",
          operator: "Op",
          rules_of_engagement: roe
        })
      )

    {:ok, req} =
      OperationRequest.new(%{
        capability: "social.observe.public",
        action: "social.observe.public",
        target: "https://target.com",
        purpose: "Test",
        authorization_context: auth
      })

    assert req.capability == "social.observe.public"
  end

  test "non-map authorization_context is a validation error, not a crash" do
    assert {:error, errors} =
             OperationRequest.new(%{
               capability: "social.observe.public",
               action: "observe",
               target: "https://example.com/a",
               purpose: "research",
               authorization_context: "not-a-map"
             })

    assert "authorization_context must be a map" in errors
  end

  test "non-map attributes are a validation error" do
    assert {:error, ["operation request attributes must be a map"]} = OperationRequest.new(:bogus)
  end

  describe "closed vocabularies" do
    setup do
      {:ok, roe} = RulesOfEngagement.new(%{id: "R", target_set: ["*"], allowed_actions: ["*"]})

      {:ok, auth} =
        AuthorizationContext.new(
          PrismaticOsintSocialMedia.TestFixtures.auth(%{
            id: "A",
            authority_type: :public_information_research,
            authority_reference: "R",
            organization: "O",
            operator: "Op",
            rules_of_engagement: roe
          })
        )

      %{auth: auth, roe: roe}
    end

    defp attrs(auth, overrides) do
      Map.merge(
        %{
          capability: "social.observe.public",
          action: "social.observe.public",
          target: "https://target.com",
          purpose: "Test",
          authorization_context: auth
        },
        Map.new(overrides)
      )
    end

    defp rejected?(auth, field, value) do
      case OperationRequest.new(attrs(auth, [{field, value}])) do
        {:error, errors} -> Enum.any?(errors, &String.starts_with?(&1, Atom.to_string(field)))
        {:ok, _req} -> false
      end
    end

    test "an invalid atom key is not masked by a valid string key", %{auth: auth} do
      for {field, bad, good} <- [
            {:target, nil, "https://target.com"},
            {:capability, 42, "social.observe.public"},
            {:environment, :moon, "production"},
            {:operator_identity, "", "Op"}
          ] do
        attrs = attrs(auth, [{field, bad}]) |> Map.put(Atom.to_string(field), good)

        assert {:error, errors} = OperationRequest.new(attrs), "#{field} accepted"
        assert Enum.any?(errors, &String.starts_with?(&1, Atom.to_string(field)))
      end
    end

    test "a valid atom key wins over an invalid string key", %{auth: auth} do
      attrs = attrs(auth, environment: :staging) |> Map.put("environment", "moon")

      assert {:ok, %OperationRequest{environment: :staging}} = OperationRequest.new(attrs)
    end

    test "the enums are the ones PolicyEngine enforces" do
      assert RequestVocabulary.values(:environment) == PolicyEngine.environments()
    end

    test "defaults are atoms from the vocabularies", %{auth: auth} do
      assert {:ok, req} = OperationRequest.new(attrs(auth, []))
      assert req.environment == :staging
      assert req.data_classification == :unclassified
      assert req.expected_impact == :low
      assert req.evidence_requirements == [:dom_capture, :sha256_hash]
      assert req.operator_identity == "Op"
    end

    test "environment", %{auth: auth} do
      for env <- RequestVocabulary.values(:environment) do
        assert {:ok, %{environment: ^env}} = OperationRequest.new(attrs(auth, environment: env))
      end

      for bad <- [:prod, "prod", "PRODUCTION", nil, 1, self()] do
        assert rejected?(auth, :environment, bad), inspect(bad)
      end
    end

    test "data_classification", %{auth: auth} do
      for value <- RequestVocabulary.values(:data_classification) do
        assert {:ok, %{data_classification: ^value}} =
                 OperationRequest.new(attrs(auth, data_classification: value))
      end

      for bad <- [:secret, "top_secret", nil, 3] do
        assert rejected?(auth, :data_classification, bad), inspect(bad)
      end
    end

    test "expected_impact", %{auth: auth} do
      for value <- RequestVocabulary.values(:expected_impact) do
        assert {:ok, %{expected_impact: ^value}} =
                 OperationRequest.new(attrs(auth, expected_impact: value))
      end

      for bad <- [:severe, "High", nil, 10] do
        assert rejected?(auth, :expected_impact, bad), inspect(bad)
      end
    end

    test "evidence_requirements", %{auth: auth} do
      all = RequestVocabulary.values(:evidence_requirement)

      assert {:ok, %{evidence_requirements: ^all}} =
               OperationRequest.new(attrs(auth, evidence_requirements: all))

      assert {:ok, %{evidence_requirements: []}} =
               OperationRequest.new(attrs(auth, evidence_requirements: []))

      for bad <- [:dom_capture, [:telepathy], ["nope"], [nil], [:dom_capture | :x], nil] do
        assert rejected?(auth, :evidence_requirements, bad), inspect(bad)
      end
    end

    test "operator_identity must be a non-empty string", %{auth: auth} do
      assert {:ok, %{operator_identity: "analyst"}} =
               OperationRequest.new(attrs(auth, operator_identity: "analyst"))

      for bad <- ["", nil, :root, 42, self()] do
        assert rejected?(auth, :operator_identity, bad), inspect(bad)
      end
    end

    test "string keys and string values go through the explicit tables", %{auth: auth} do
      assert {:ok, req} =
               OperationRequest.new(%{
                 "capability" => "social.observe.public",
                 "action" => "social.observe.public",
                 "target" => "https://target.com",
                 "purpose" => "Test",
                 "authorization_context" => auth,
                 "environment" => "lab_fixture",
                 "data_classification" => "confidential",
                 "expected_impact" => "critical",
                 "evidence_requirements" => ["dom_capture", "signed_approval"],
                 "operator_identity" => "analyst"
               })

      assert req.environment == :lab_fixture
      assert req.data_classification == :confidential
      assert req.expected_impact == :critical
      assert req.evidence_requirements == [:dom_capture, :signed_approval]
      assert req.operator_identity == "analyst"

      assert {:error, errors} =
               OperationRequest.new(%{
                 "capability" => "social.observe.public",
                 "action" => "social.observe.public",
                 "target" => "https://target.com",
                 "purpose" => "Test",
                 "authorization_context" => auth,
                 "environment" => "not_an_environment_atom_#{System.unique_integer()}"
               })

      assert Enum.any?(errors, &String.starts_with?(&1, "environment"))
    end

    test "an engagement is a %RestrictedEngagement{} or nil", %{auth: auth, roe: roe} do
      {:ok, eng} =
        %{id: "ENG-1", sponsor: "S", rules_of_engagement: roe, target_scope: ["*"]}
        |> PrismaticOsintSocialMedia.TestFixtures.engagement()
        |> RestrictedEngagement.new()

      assert {:ok, %{engagement: ^eng}} = OperationRequest.new(attrs(auth, engagement: eng))

      assert {:ok, %{engagement: ^eng}} =
               OperationRequest.new(attrs(auth, [{"engagement", eng}]))

      assert {:ok, %{engagement: nil}} = OperationRequest.new(attrs(auth, engagement: nil))

      for bad <- [Map.from_struct(eng), "ENG-1", %{id: "ENG-1"}, roe] do
        assert {:error, errors} = OperationRequest.new(attrs(auth, engagement: bad))
        assert "engagement must be a %RestrictedEngagement{}" in errors
      end
    end

    test "capability, action, target and purpose are non-empty strings, never coerced",
         %{auth: auth} do
      for field <- [:capability, :action, :target, :purpose],
          bad <- [nil, "", :atom, 42, ["a"], ~c"abc", URI.parse("https://x"), self()] do
        assert rejected?(auth, field, bad), "#{field}: #{inspect(bad)} accepted"
      end
    end

    test "engagement_id is nil or a non-empty string", %{auth: auth} do
      assert {:ok, %{engagement_id: "ENG-1"}} =
               OperationRequest.new(attrs(auth, engagement_id: "ENG-1"))

      for bad <- ["", :eng, 1, self()] do
        assert rejected?(auth, :engagement_id, bad), inspect(bad)
      end
    end

    test "a hand-built or edited context struct is refused by new/1", %{auth: auth} do
      hand_built = %AuthorizationContext{
        id: "A",
        authority_type: :owned_asset,
        authority_reference: "R",
        organization: "O",
        operator: "Op",
        rules_of_engagement: auth.rules_of_engagement,
        target_scope: ["*"],
        permitted_capabilities: ["*"]
      }

      for ctx <- [hand_built, %{auth | target_scope: ["https://evil.example/*"]}] do
        assert {:error, [message]} = OperationRequest.new(attrs(auth, authorization_context: ctx))
        assert message =~ "authorization_context failed its integrity check"
      end
    end

    test "an edited engagement struct is refused by new/1", %{auth: auth, roe: roe} do
      {:ok, eng} =
        %{id: "ENG-1", sponsor: "S", rules_of_engagement: roe, target_scope: ["*"]}
        |> PrismaticOsintSocialMedia.TestFixtures.engagement()
        |> RestrictedEngagement.new()

      assert {:error, ["engagement failed its integrity check"]} =
               OperationRequest.new(attrs(auth, engagement: %{eng | capability_grants: ["x"]}))
    end

    test "a struct that is not a context is an error, not passed to new/1", %{
      auth: auth,
      roe: roe
    } do
      {:ok, eng} =
        %{id: "ENG-1", sponsor: "S", rules_of_engagement: roe, target_scope: ["*"]}
        |> PrismaticOsintSocialMedia.TestFixtures.engagement()
        |> RestrictedEngagement.new()

      for other <- [eng, roe, URI.parse("https://x"), ~U[2026-01-01 00:00:00Z]] do
        assert {:error, [message]} =
                 OperationRequest.new(attrs(auth, authorization_context: other))

        assert message =~ "authorization_context must be a map or %AuthorizationContext{}"
      end
    end

    test "the operator taken from the context is validated too", %{auth: auth} do
      # Carries a valid MAC, so only the resolved-default check can refuse it.
      forged = %{auth | operator: nil}
      fields = forged |> Map.from_struct() |> Map.delete(:integrity_mac)
      {:ok, mac} = PrismaticOsintSocialMedia.NodeMac.sign(:authorization_context, fields)
      forged = %{forged | integrity_mac: mac}
      assert :ok = AuthorizationContext.verify_integrity(forged)

      for operator <- [nil, "", :op, 7] do
        ctx = %{forged | operator: operator}
        fields = ctx |> Map.from_struct() |> Map.delete(:integrity_mac)
        {:ok, mac} = PrismaticOsintSocialMedia.NodeMac.sign(:authorization_context, fields)

        assert {:error, [message]} =
                 OperationRequest.new(
                   attrs(auth, authorization_context: %{ctx | integrity_mac: mac})
                 )

        assert message =~ "operator_identity must be a non-empty string"
      end

      # An explicit identity still overrides the context's operator.
      ctx = %{forged | integrity_mac: mac}

      assert {:ok, %{operator_identity: "analyst"}} =
               OperationRequest.new(
                 attrs(auth, authorization_context: ctx, operator_identity: "analyst")
               )
    end
  end
end
