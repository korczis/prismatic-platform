defmodule PrismaticVisitorIntelligence.Schemas.VisitorFeatureTest do
  @moduledoc """
  Tests for VisitorFeature Ecto schema.

  Covers:
  - Changeset validation
  - Feature extraction conversion
  - Intent score calculation
  - Category extraction
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Schemas.VisitorFeature

  @valid_attrs %{
    session_id: Ecto.UUID.generate(),
    viewed_pricing: true,
    viewed_demo: false,
    pages_viewed: 5,
    time_on_site_seconds: 300,
    depth_score: 0.8,
    return_visitor: false,
    scroll_depth_avg: 0.65,
    business_hours_visit: true,
    weekday_visit: true,
    time_of_day: "afternoon",
    company_size: "medium",
    company_is_tech: true
  }

  describe "changeset/2" do
    test "valid changeset with all required fields" do
      changeset = VisitorFeature.changeset(%VisitorFeature{}, @valid_attrs)
      assert changeset.valid?
    end

    test "invalid without session_id" do
      attrs = Map.delete(@valid_attrs, :session_id)
      changeset = VisitorFeature.changeset(%VisitorFeature{}, attrs)
      refute changeset.valid?
      assert %{session_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates depth_score range 0.0-1.0" do
      # Valid at boundaries
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | depth_score: 0.0})
      assert changeset.valid?

      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | depth_score: 1.0})
      assert changeset.valid?

      # Invalid outside boundaries
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | depth_score: -0.1})
      refute changeset.valid?

      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | depth_score: 1.1})
      refute changeset.valid?
    end

    test "validates scroll_depth_avg range 0.0-1.0" do
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | scroll_depth_avg: 1.5})
      refute changeset.valid?
    end

    test "validates confidence_score range 0.0-1.0" do
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | confidence_score: 2.0})
      refute changeset.valid?
    end

    test "validates pages_viewed is non-negative" do
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | pages_viewed: -1})
      refute changeset.valid?
    end

    test "validates time_on_site_seconds is non-negative" do
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | time_on_site_seconds: -10})
      refute changeset.valid?
    end

    test "validates time_of_day inclusion" do
      # Valid values
      for tod <- ~w(morning afternoon evening night unknown) do
        changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | time_of_day: tod})
        assert changeset.valid?, "Expected #{tod} to be valid"
      end

      # Invalid value
      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | time_of_day: "midnight"})
      refute changeset.valid?
    end

    test "validates company_size inclusion when present" do
      for size <- ~w(small medium large enterprise unknown) do
        changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | company_size: size})
        assert changeset.valid?, "Expected #{size} to be valid"
      end

      changeset = VisitorFeature.changeset(%VisitorFeature{}, %{@valid_attrs | company_size: "huge"})
      refute changeset.valid?
    end

    test "allows nil company_size" do
      attrs = Map.delete(@valid_attrs, :company_size)
      changeset = VisitorFeature.changeset(%VisitorFeature{}, attrs)
      assert changeset.valid?
    end
  end

  describe "from_extraction/2" do
    test "creates struct from session_id and features map" do
      features = %{
        viewed_pricing: true,
        viewed_demo: true,
        pages_viewed: 10,
        time_on_site_seconds: 600,
        depth_score: 0.9,
        business_hours_visit: true,
        weekday_visit: true,
        time_of_day: "morning",
        company_size: "enterprise",
        company_is_tech: true
      }

      session_id = Ecto.UUID.generate()
      result = VisitorFeature.from_extraction(session_id, features)

      assert result.session_id == session_id
      assert result.viewed_pricing == true
      assert result.viewed_demo == true
      assert result.pages_viewed == 10
      assert result.time_on_site_seconds == 600
      assert result.depth_score == 0.9
      assert result.extraction_version == "2.1"
    end

    test "applies defaults for missing features" do
      result = VisitorFeature.from_extraction(Ecto.UUID.generate(), %{})

      assert result.viewed_pricing == false
      assert result.pages_viewed == 0
      assert result.time_on_site_seconds == 0
      assert result.depth_score == 0.0
      assert result.time_of_day == "unknown"
      assert result.company_is_tech == false
    end

    test "calculates confidence score based on feature completeness" do
      # Empty features = low confidence
      empty_result = VisitorFeature.from_extraction(Ecto.UUID.generate(), %{})
      assert empty_result.confidence_score == 0.0

      # Full features = higher confidence
      full_features = %{
        viewed_pricing: true,
        viewed_demo: true,
        viewed_enterprise: true,
        viewed_security: true,
        pages_viewed: 10,
        time_on_site_seconds: 500,
        depth_score: 0.8,
        return_visitor: true,
        scroll_depth_avg: 0.7,
        business_hours_visit: true,
        weekday_visit: true,
        time_of_day: "afternoon",
        company_size: "large",
        company_industry: "Technology",
        company_is_tech: true
      }
      full_result = VisitorFeature.from_extraction(Ecto.UUID.generate(), full_features)
      assert full_result.confidence_score > 0.5
    end
  end

  describe "calculate_intent_score/1" do
    test "returns 0.0 for no high-value pages viewed" do
      feature = %VisitorFeature{
        session_id: Ecto.UUID.generate(),
        viewed_pricing: false,
        viewed_demo: false,
        viewed_enterprise: false,
        viewed_contact: false,
        viewed_case_studies: false,
        viewed_security: false,
        viewed_api_docs: false
      }

      assert VisitorFeature.calculate_intent_score(feature) == 0.0
    end

    test "returns full score for all high-value pages viewed" do
      feature = %VisitorFeature{
        session_id: Ecto.UUID.generate(),
        viewed_pricing: true,
        viewed_demo: true,
        viewed_enterprise: true,
        viewed_contact: true,
        viewed_case_studies: true,
        viewed_security: true,
        viewed_api_docs: true
      }

      score = VisitorFeature.calculate_intent_score(feature)
      assert score == 1.0
    end

    test "pricing + demo gives highest weight" do
      feature = %VisitorFeature{
        session_id: Ecto.UUID.generate(),
        viewed_pricing: true,
        viewed_demo: true,
        viewed_enterprise: false,
        viewed_contact: false,
        viewed_case_studies: false,
        viewed_security: false,
        viewed_api_docs: false
      }

      score = VisitorFeature.calculate_intent_score(feature)
      assert score == 0.45  # 0.25 + 0.20
    end
  end

  describe "intent_categories/1" do
    test "returns list of viewed categories" do
      feature = %VisitorFeature{
        session_id: Ecto.UUID.generate(),
        viewed_pricing: true,
        viewed_demo: false,
        viewed_enterprise: true,
        viewed_security: false,
        viewed_api_docs: false,
        viewed_case_studies: false,
        viewed_integrations: true,
        viewed_about: false,
        viewed_careers: false,
        viewed_blog: true,
        viewed_support: false,
        viewed_contact: false
      }

      categories = VisitorFeature.intent_categories(feature)

      assert :pricing in categories
      assert :enterprise in categories
      assert :integrations in categories
      assert :blog in categories
      refute :demo in categories
      refute :security in categories
    end

    test "returns empty list when no pages viewed" do
      feature = %VisitorFeature{
        session_id: Ecto.UUID.generate(),
        viewed_pricing: false,
        viewed_demo: false,
        viewed_enterprise: false,
        viewed_security: false,
        viewed_api_docs: false,
        viewed_case_studies: false,
        viewed_integrations: false,
        viewed_about: false,
        viewed_careers: false,
        viewed_blog: false,
        viewed_support: false,
        viewed_contact: false
      }

      assert VisitorFeature.intent_categories(feature) == []
    end
  end

  # Helper function for extracting errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
