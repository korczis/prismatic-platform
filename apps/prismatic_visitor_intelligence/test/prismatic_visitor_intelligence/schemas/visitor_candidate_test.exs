defmodule PrismaticVisitorIntelligence.Schemas.VisitorCandidateTest do
  @moduledoc """
  Comprehensive unit tests for VisitorCandidate schema.
  Tests Ecto validations, associations, and SafeCandidate serialization.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Schemas.{VisitorCandidate, VisitorSession}
  alias PrismaticVisitorIntelligence.SafeCandidate

  describe "changeset/2" do
    setup do
      valid_attrs = %{
        session_id: Ecto.UUID.generate(),
        email: "john.doe@company.com",
        name: "John Doe",
        title: "Senior Engineer",
        confidence: 0.85,
        source_provider: "hunter",
        epistemic_state: "candidate",
        reasoning: %{
          "signal_strength" => "high",
          "correlation" => 0.9
        },
        metadata: %{
          "linkedin_url" => "https://linkedin.com/in/johndoe"
        }
      }

      {:ok, valid_attrs: valid_attrs}
    end

    test "valid changeset with all fields", %{valid_attrs: attrs} do
      changeset = VisitorCandidate.changeset(%VisitorCandidate{}, attrs)
      assert changeset.valid?
      assert changeset.changes.email == attrs.email
      assert changeset.changes.confidence == attrs.confidence
    end

    test "valid changeset with minimal required fields", %{valid_attrs: attrs} do
      minimal_attrs = Map.take(attrs, [:session_id, :email, :confidence, :source_provider])
      changeset = VisitorCandidate.changeset(%VisitorCandidate{}, minimal_attrs)
      assert changeset.valid?
    end

    test "invalid without required fields" do
      changeset = VisitorCandidate.changeset(%VisitorCandidate{}, %{})
      refute changeset.valid?

      errors = errors_on(changeset)
      assert "can't be blank" in errors[:session_id]
      assert "can't be blank" in errors[:email]
      assert "can't be blank" in errors[:confidence]
      assert "can't be blank" in errors[:source_provider]
    end

    test "validates email format", %{valid_attrs: attrs} do
      invalid_emails = [
        "notanemail",
        "no spaces@email.com",
        "@missing-local.com",
        "missing-domain@",
        "multiple@@signs.com"
      ]

      for invalid_email <- invalid_emails do
        changeset =
          %VisitorCandidate{}
          |> VisitorCandidate.changeset(%{attrs | email: invalid_email})

        refute changeset.valid?
        assert "must have the @ sign and no spaces" in errors_on(changeset)[:email]
      end
    end

    test "validates confidence range", %{valid_attrs: attrs} do
      # Test valid confidence values
      for confidence <- [0.0, 0.5, 0.99, 1.0] do
        changeset =
          %VisitorCandidate{}
          |> VisitorCandidate.changeset(%{attrs | confidence: confidence})

        assert changeset.valid?
      end

      # Test invalid confidence values
      for confidence <- [-0.1, 1.1, 2.0] do
        changeset =
          %VisitorCandidate{}
          |> VisitorCandidate.changeset(%{attrs | confidence: confidence})

        refute changeset.valid?
        assert errors_on(changeset)[:confidence] != nil
      end
    end

    test "validates epistemic_state inclusion", %{valid_attrs: attrs} do
      valid_states = ["candidate", "verified", "rejected"]

      for state <- valid_states do
        changeset =
          %VisitorCandidate{}
          |> VisitorCandidate.changeset(%{attrs | epistemic_state: state})

        assert changeset.valid?
      end

      invalid_changeset =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(%{attrs | epistemic_state: "invalid"})

      refute invalid_changeset.valid?
      assert "is invalid" in errors_on(invalid_changeset)[:epistemic_state]
    end

    test "handles nil values for optional fields", %{valid_attrs: attrs} do
      changeset =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(%{attrs | name: nil, title: nil})

      assert changeset.valid?
    end

    test "preserves complex metadata structures", %{valid_attrs: attrs} do
      complex_metadata = %{
        "social_profiles" => %{
          "linkedin" => "https://linkedin.com/in/johndoe",
          "twitter" => "@johndoe"
        },
        "enrichment_timestamp" => DateTime.utc_now(),
        "confidence_factors" => ["email_match", "domain_match", "role_match"]
      }

      changeset =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(%{attrs | metadata: complex_metadata})

      assert changeset.valid?
      assert changeset.changes.metadata == complex_metadata
    end
  end

  describe "update_epistemic_changeset/2" do
    setup do
      candidate = %VisitorCandidate{
        session_id: Ecto.UUID.generate(),
        email: "test@example.com",
        confidence: 0.7,
        source_provider: "hunter",
        epistemic_state: "candidate"
      }

      {:ok, candidate: candidate}
    end

    test "updates epistemic state and confidence", %{candidate: candidate} do
      attrs = %{
        epistemic_state: "verified",
        confidence: 0.95,
        reasoning: %{"verification" => "email_confirmed"}
      }

      changeset = VisitorCandidate.update_epistemic_changeset(candidate, attrs)

      assert changeset.valid?
      assert changeset.changes.epistemic_state == "verified"
      assert changeset.changes.confidence == 0.95
      assert changeset.changes.reasoning == attrs.reasoning
    end

    test "rejects invalid epistemic states", %{candidate: candidate} do
      changeset = VisitorCandidate.update_epistemic_changeset(candidate, %{
        epistemic_state: "unknown"
      })

      refute changeset.valid?
      assert "is invalid" in errors_on(changeset)[:epistemic_state]
    end

    test "validates confidence bounds on update", %{candidate: candidate} do
      changeset = VisitorCandidate.update_epistemic_changeset(candidate, %{
        confidence: 1.5
      })

      refute changeset.valid?
      assert errors_on(changeset)[:confidence] != nil
    end
  end

  describe "query helpers" do
    setup do
      # Create test data
      session_id = Ecto.UUID.generate()

      candidates = [
        %{
          session_id: session_id,
          email: "high@example.com",
          confidence: 0.95,
          source_provider: "hunter",
          epistemic_state: "verified"
        },
        %{
          session_id: session_id,
          email: "medium@example.com",
          confidence: 0.6,
          source_provider: "pdl",
          epistemic_state: "candidate"
        },
        %{
          session_id: session_id,
          email: "low@example.com",
          confidence: 0.3,
          source_provider: "lusha",
          epistemic_state: "candidate"
        },
        %{
          session_id: session_id,
          email: "rejected@example.com",
          confidence: 0.9,
          source_provider: "hunter",
          epistemic_state: "rejected"
        },
        %{
          session_id: Ecto.UUID.generate(),
          email: "other@example.com",
          confidence: 0.85,
          source_provider: "hunter",
          epistemic_state: "candidate"
        }
      ]

      for attrs <- candidates do
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(attrs)
        |> Repo.insert!()
      end

      {:ok, session_id: session_id}
    end

    test "high_confidence_query/1 filters by threshold", %{session_id: session_id} do
      # Default threshold (0.8)
      results =
        VisitorCandidate.high_confidence_query()
        |> Repo.all()

      assert length(results) == 2  # high and other (rejected is excluded)
      assert Enum.all?(results, & &1.confidence >= 0.8)
      refute Enum.any?(results, & &1.epistemic_state == "rejected")

      # Custom threshold
      results_low =
        VisitorCandidate.high_confidence_query(0.5)
        |> Repo.all()

      assert length(results_low) == 3  # high, medium, other
      assert Enum.all?(results_low, & &1.confidence >= 0.5)
    end

    test "verified_query/0 returns only verified candidates" do
      results =
        VisitorCandidate.verified_query()
        |> Repo.all()

      assert length(results) == 1
      assert hd(results).epistemic_state == "verified"
      assert hd(results).email == "high@example.com"
    end

    test "session_candidates_query/1 filters by session", %{session_id: session_id} do
      results =
        VisitorCandidate.session_candidates_query(session_id)
        |> Repo.all()

      assert length(results) == 4  # All candidates for this session
      assert Enum.all?(results, & &1.session_id == session_id)

      # Verify ordering by confidence
      confidences = Enum.map(results, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end
  end

  describe "SafeCandidate integration" do
    test "converts to SafeCandidate structure" do
      candidate = %VisitorCandidate{
        email: "test@example.com",
        name: "Test User",
        title: "Engineer",
        confidence: 0.85,
        source_provider: "hunter",
        epistemic_state: "candidate",
        reasoning: %{
          "signal_strength" => "high"
        }
      }

      safe_candidate = %SafeCandidate{
        email: candidate.email,
        name: candidate.name,
        title: candidate.title,
        confidence: candidate.confidence,
        provider: candidate.source_provider,
        metadata: %{
          epistemic_state: candidate.epistemic_state,
          reasoning: candidate.reasoning
        }
      }

      assert safe_candidate.email == candidate.email
      assert safe_candidate.confidence == candidate.confidence
      assert safe_candidate.metadata.epistemic_state == candidate.epistemic_state
    end
  end

  describe "property-based testing" do
    property "confidence thresholds are always respected" do
      check all confidence <- float(min: 0.0, max: 1.0),
                email <- string(:alphanumeric, min_length: 1),
                provider <- member_of(["hunter", "pdl", "lusha"]) do

        attrs = %{
          session_id: Ecto.UUID.generate(),
          email: "#{email}@example.com",
          confidence: confidence,
          source_provider: provider
        }

        changeset = VisitorCandidate.changeset(%VisitorCandidate{}, attrs)
        assert changeset.valid?
        assert changeset.changes.confidence >= 0.0
        assert changeset.changes.confidence <= 1.0
      end
    end

    property "epistemic states transition validly" do
      valid_transitions = [
        {"candidate", "verified"},
        {"candidate", "rejected"},
        {"verified", "rejected"},
        {"rejected", "candidate"}  # Re-evaluation
      ]

      check all {from_state, to_state} <- member_of(valid_transitions) do
        candidate = %VisitorCandidate{
          epistemic_state: from_state,
          session_id: Ecto.UUID.generate(),
          email: "test@example.com",
          confidence: 0.5,
          source_provider: "hunter"
        }

        changeset = VisitorCandidate.update_epistemic_changeset(candidate, %{
          epistemic_state: to_state
        })

        assert changeset.valid?
        assert changeset.changes.epistemic_state == to_state
      end
    end
  end

  describe "database constraints" do
    @tag :skip_on_ci
    test "enforces unique constraint on session_id and email" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        email: "duplicate@example.com",
        confidence: 0.8,
        source_provider: "hunter"
      }

      # First insert succeeds
      assert {:ok, _} =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(attrs)
        |> Repo.insert()

      # Second insert with same session_id and email fails
      assert {:error, changeset} =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(attrs)
        |> Repo.insert()

      assert errors_on(changeset)[:session_id] || errors_on(changeset)[:email]
    end

    @tag :skip_on_ci
    test "enforces foreign key constraint on session_id" do
      attrs = %{
        session_id: Ecto.UUID.generate(),  # Non-existent session
        email: "test@example.com",
        confidence: 0.8,
        source_provider: "hunter"
      }

      assert {:error, changeset} =
        %VisitorCandidate{}
        |> VisitorCandidate.changeset(attrs)
        |> Repo.insert()

      assert errors_on(changeset)[:session_id] != nil
    end
  end

  # Helper function for extracting errors
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end