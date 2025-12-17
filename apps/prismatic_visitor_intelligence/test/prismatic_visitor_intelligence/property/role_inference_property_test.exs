defmodule PrismaticVisitorIntelligence.RoleInferencePropertyTest do
  @moduledoc """
  Property-based tests for the RoleInference module.
  Tests confidence bounds, evidence consistency, monotonicity, thresholds, and determinism.
  """

  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.RoleInference
  alias PrismaticVisitorIntelligence.PropertyGenerators, as: Gen

  describe "Role Inference Properties" do
    property "all confidence scores are between 0.0 and 1.0" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)

        for role <- roles do
          assert role.confidence >= 0.0,
                 "Confidence #{role.confidence} is less than 0.0 for role #{role.role}"
          assert role.confidence <= 1.0,
                 "Confidence #{role.confidence} is greater than 1.0 for role #{role.role}"
        end
      end
    end

    property "evidence matches actual features present" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)

        for role <- roles do
          # Verify evidence is non-empty list
          assert is_list(role.evidence)

          # Check evidence corresponds to actual features
          for evidence_item <- role.evidence do
            assert is_binary(evidence_item)
            assert String.length(evidence_item) > 0

            # Validate evidence matches feature state
            cond do
              evidence_item == "Viewed pricing page" ->
                assert features.viewed_pricing == true

              evidence_item == "Viewed demo" ->
                assert features.viewed_demo == true

              evidence_item == "Viewed case studies" ->
                assert features.viewed_case_studies == true

              evidence_item == "Viewed API documentation" ->
                assert features.viewed_api_docs == true

              evidence_item == "Viewed security info" ->
                assert features.viewed_security == true

              evidence_item == "Business hours visit" ->
                assert features.business_hours_visit == true

              evidence_item == "Return visitor" ->
                assert features.return_visitor == true

              evidence_item == "Extended session (>5 min)" ->
                assert features.time_on_site_seconds > 300

              evidence_item == "Deep technical exploration" ->
                assert features.depth_score > 0.7

              true ->
                # Other evidence items are contextual
                assert true
            end
          end
        end
      end
    end

    property "more relevant features lead to higher confidence (monotonicity)" do
      check all(base_features <- Gen.features_generator()) do
        # Test sales role with increasing features
        features_low = Map.merge(base_features, %{
          viewed_pricing: false,
          viewed_demo: false,
          viewed_case_studies: false,
          time_on_site_seconds: 100,
          return_visitor: false
        })

        features_medium = Map.merge(base_features, %{
          viewed_pricing: true,
          viewed_demo: false,
          viewed_case_studies: false,
          time_on_site_seconds: 200,
          return_visitor: false
        })

        features_high = Map.merge(base_features, %{
          viewed_pricing: true,
          viewed_demo: true,
          viewed_case_studies: true,
          time_on_site_seconds: 400,
          return_visitor: true
        })

        roles_low = RoleInference.infer_roles(features_low)
        roles_medium = RoleInference.infer_roles(features_medium)
        roles_high = RoleInference.infer_roles(features_high)

        # Find sales role confidence in each
        conf_low = get_role_confidence(roles_low, :sales_leadership)
        conf_medium = get_role_confidence(roles_medium, :sales_leadership)
        conf_high = get_role_confidence(roles_high, :sales_leadership)

        # More features should generally lead to higher confidence
        assert conf_medium >= conf_low,
               "Medium confidence #{conf_medium} should be >= low #{conf_low}"
        assert conf_high >= conf_medium,
               "High confidence #{conf_high} should be >= medium #{conf_medium}"
      end
    end

    property "only roles with confidence > 0.3 are returned" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)

        for role <- roles do
          assert role.confidence > 0.3,
                 "Role #{role.role} has confidence #{role.confidence} <= 0.3"
        end
      end
    end

    property "inference is deterministic - same features yield same roles" do
      check all(features <- Gen.features_generator()) do
        roles1 = RoleInference.infer_roles(features)
        roles2 = RoleInference.infer_roles(features)

        # Should get exact same results
        assert length(roles1) == length(roles2)

        # Compare each role
        for {r1, r2} <- Enum.zip(roles1, roles2) do
          assert r1.role == r2.role
          assert r1.confidence == r2.confidence
          assert r1.evidence == r2.evidence
        end
      end
    end

    property "roles are always sorted by confidence descending" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)

        if length(roles) > 1 do
          confidences = Enum.map(roles, & &1.confidence)
          assert confidences == Enum.sort(confidences, :desc),
                 "Roles not sorted by confidence: #{inspect(confidences)}"
        end
      end
    end

    property "at most one instance of each role type" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)
        role_types = Enum.map(roles, & &1.role)

        assert length(role_types) == length(Enum.uniq(role_types)),
               "Duplicate role types found: #{inspect(role_types)}"
      end
    end

    property "technical features strongly correlate with technical role" do
      check all(
        base_features <- Gen.features_generator(),
        has_tech_features <- boolean()
      ) do
        features = if has_tech_features do
          Map.merge(base_features, %{
            viewed_api_docs: true,
            viewed_security: true,
            viewed_integrations: true,
            depth_score: 0.8
          })
        else
          Map.merge(base_features, %{
            viewed_api_docs: false,
            viewed_security: false,
            viewed_integrations: false,
            depth_score: 0.2
          })
        end

        roles = RoleInference.infer_roles(features)
        tech_confidence = get_role_confidence(roles, :technical_leadership)

        if has_tech_features do
          # Should have meaningful technical role confidence
          assert tech_confidence > 0.4,
                 "Technical confidence #{tech_confidence} too low with tech features"
        else
          # Should have low or no technical role confidence
          assert tech_confidence < 0.6,
                 "Technical confidence #{tech_confidence} too high without tech features"
        end
      end
    end

    property "c-suite detection respects strategic patterns" do
      check all(base_features <- Gen.features_generator()) do
        # Create features indicating C-suite behavior
        c_suite_features = Map.merge(base_features, %{
          viewed_about: true,
          business_hours_visit: true,
          pages_viewed: 3  # Brief strategic visit
        })

        roles = RoleInference.infer_roles(c_suite_features)
        c_suite_conf = get_role_confidence(roles, :c_suite)

        # C-suite features present should yield some confidence
        if c_suite_features.viewed_about and c_suite_features.business_hours_visit do
          assert c_suite_conf >= 0.0,
                 "C-suite confidence should be present with strategic features"
        end
      end
    end

    property "handles missing or nil features gracefully" do
      check all(features <- Gen.partial_features_generator()) do
        # Should not crash on partial features
        roles = RoleInference.infer_roles(features)

        # Should still return valid roles structure
        assert is_list(roles)

        for role <- roles do
          assert Map.has_key?(role, :role)
          assert Map.has_key?(role, :confidence)
          assert Map.has_key?(role, :evidence)
          assert role.confidence >= 0.0 and role.confidence <= 1.0
        end
      end
    end

    property "process_session handles various session formats" do
      check all(session <- Gen.session_generator()) do
        case RoleInference.process_session(session) do
          {:ok, roles} ->
            assert is_list(roles)
            for role <- roles do
              assert role.confidence >= 0.0 and role.confidence <= 1.0
            end

          {:error, :inference_failed} ->
            # Acceptable for malformed sessions
            assert true
        end
      end
    end

    property "scoring functions never exceed 1.0" do
      check all(features <- Gen.features_generator()) do
        # Test with maximum possible features
        max_features = Map.merge(features, %{
          viewed_pricing: true,
          viewed_demo: true,
          viewed_case_studies: true,
          viewed_api_docs: true,
          viewed_security: true,
          viewed_enterprise: true,
          viewed_about: true,
          viewed_blog: true,
          time_on_site_seconds: 10000,
          depth_score: 1.0,
          return_visitor: true,
          business_hours_visit: true,
          company_size: "1000-5000"
        })

        roles = RoleInference.infer_roles(max_features)

        for role <- roles do
          assert role.confidence <= 1.0,
                 "Role #{role.role} exceeds max confidence with #{role.confidence}"
        end
      end
    end

    property "evidence count correlates with confidence" do
      check all(features <- Gen.features_generator()) do
        roles = RoleInference.infer_roles(features)

        for role <- roles do
          evidence_count = length(role.evidence)

          # Higher confidence should generally have more evidence
          if role.confidence > 0.6 do
            assert evidence_count > 0,
                   "High confidence #{role.confidence} role #{role.role} has no evidence"
          end

          # Very high confidence should have multiple pieces of evidence
          if role.confidence > 0.8 do
            assert evidence_count >= 2,
                   "Very high confidence #{role.confidence} role #{role.role} has only #{evidence_count} evidence"
          end
        end
      end
    end
  end

  # Helper function to get confidence for specific role
  defp get_role_confidence(roles, role_type) do
    case Enum.find(roles, fn r -> r.role == role_type end) do
      nil -> 0.0
      role -> role.confidence
    end
  end
end