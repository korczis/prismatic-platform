defmodule PrismaticVisitorIntelligence.Schemas.VisitorInferenceTest do
  @moduledoc """
  Comprehensive unit tests for VisitorInference schema.
  Tests epistemic metadata validation, confidence thresholds, and inference logic.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Schemas.VisitorInference

  describe "changeset/2" do
    setup do
      valid_attrs = %{
        session_id: Ecto.UUID.generate(),
        inference_type: "role",
        confidence: 0.85,
        value: %{
          "role" => "Engineering Manager",
          "department" => "Engineering",
          "seniority" => "senior"
        },
        reasoning: %{
          "signals" => ["page_views", "time_on_site", "content_interaction"],
          "correlation" => 0.9
        },
        epistemic_metadata: %{
          "uncertainty" => 0.15,
          "abstention_threshold" => 0.3,
          "confidence_interval" => [0.75, 0.95]
        },
        source: "role_inference_engine",
        version: "1.0.0"
      }

      {:ok, valid_attrs: valid_attrs}
    end

    test "valid changeset with all fields", %{valid_attrs: attrs} do
      changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
      assert changeset.valid?
      assert changeset.changes.inference_type == "role"
      assert changeset.changes.confidence == 0.85
    end

    test "valid changeset with minimal required fields" do
      minimal_attrs = %{
        session_id: Ecto.UUID.generate(),
        inference_type: "intent",
        confidence: 0.6,
        value: %{"intent" => "research"},
        source: "intent_analyzer"
      }

      changeset = VisitorInference.changeset(%VisitorInference{}, minimal_attrs)
      assert changeset.valid?
    end

    test "invalid without required fields" do
      changeset = VisitorInference.changeset(%VisitorInference{}, %{})
      refute changeset.valid?

      errors = errors_on(changeset)
      assert "can't be blank" in errors[:session_id]
      assert "can't be blank" in errors[:inference_type]
      assert "can't be blank" in errors[:confidence]
      assert "can't be blank" in errors[:value]
      assert "can't be blank" in errors[:source]
    end

    test "validates inference_type values", %{valid_attrs: attrs} do
      valid_types = ["role", "intent", "company", "behavior", "engagement"]

      for type <- valid_types do
        changeset =
          %VisitorInference{}
          |> VisitorInference.changeset(%{attrs | inference_type: type})

        assert changeset.valid?
      end

      invalid_changeset =
        %VisitorInference{}
        |> VisitorInference.changeset(%{attrs | inference_type: "invalid_type"})

      refute invalid_changeset.valid?
      assert "is invalid" in errors_on(invalid_changeset)[:inference_type]
    end

    test "validates confidence range", %{valid_attrs: attrs} do
      # Valid confidence values
      for confidence <- [0.0, 0.33, 0.67, 0.99, 1.0] do
        changeset =
          %VisitorInference{}
          |> VisitorInference.changeset(%{attrs | confidence: confidence})

        assert changeset.valid?
      end

      # Invalid confidence values
      for confidence <- [-0.1, 1.1, 2.0, -1.0] do
        changeset =
          %VisitorInference{}
          |> VisitorInference.changeset(%{attrs | confidence: confidence})

        refute changeset.valid?
        assert errors_on(changeset)[:confidence] != nil
      end
    end

    test "preserves complex value structures", %{valid_attrs: attrs} do
      complex_value = %{
        "primary_role" => "VP of Engineering",
        "secondary_roles" => ["Technical Lead", "Architect"],
        "confidence_breakdown" => %{
          "title_match" => 0.9,
          "behavior_match" => 0.8,
          "content_match" => 0.85
        },
        "predicted_interests" => ["DevOps", "Cloud Architecture", "Team Management"]
      }

      changeset =
        %VisitorInference{}
        |> VisitorInference.changeset(%{attrs | value: complex_value})

      assert changeset.valid?
      assert changeset.changes.value == complex_value
    end

    test "validates epistemic metadata structure", %{valid_attrs: attrs} do
      epistemic_data = %{
        "uncertainty" => 0.2,
        "abstention_threshold" => 0.35,
        "confidence_interval" => [0.65, 0.85],
        "knowledge_state" => "partial",
        "evidence_quality" => "high",
        "contradictions" => []
      }

      changeset =
        %VisitorInference{}
        |> VisitorInference.changeset(%{attrs | epistemic_metadata: epistemic_data})

      assert changeset.valid?
      assert changeset.changes.epistemic_metadata == epistemic_data
    end

    test "handles nil optional fields", %{valid_attrs: attrs} do
      changeset =
        %VisitorInference{}
        |> VisitorInference.changeset(%{attrs |
          reasoning: nil,
          epistemic_metadata: nil,
          version: nil
        })

      assert changeset.valid?
    end
  end

  describe "update_confidence_changeset/2" do
    setup do
      inference = %VisitorInference{
        session_id: Ecto.UUID.generate(),
        inference_type: "role",
        confidence: 0.6,
        value: %{"role" => "Engineer"},
        source: "initial_engine"
      }

      {:ok, inference: inference}
    end

    test "updates confidence and reasoning", %{inference: inference} do
      attrs = %{
        confidence: 0.9,
        reasoning: %{
          "additional_signals" => ["email_domain", "linkedin_profile"],
          "confidence_boost" => 0.3
        }
      }

      changeset = VisitorInference.update_confidence_changeset(inference, attrs)

      assert changeset.valid?
      assert changeset.changes.confidence == 0.9
      assert changeset.changes.reasoning == attrs.reasoning
    end

    test "validates updated confidence bounds", %{inference: inference} do
      changeset = VisitorInference.update_confidence_changeset(inference, %{
        confidence: 1.5
      })

      refute changeset.valid?
      assert errors_on(changeset)[:confidence] != nil
    end
  end

  describe "epistemic thresholds" do
    test "abstention when confidence below threshold" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        inference_type: "role",
        confidence: 0.25,
        value: %{"role" => "Unknown"},
        source: "role_engine",
        epistemic_metadata: %{
          "abstention_threshold" => 0.3,
          "should_abstain" => true,
          "reason" => "confidence_below_threshold"
        }
      }

      changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
      assert changeset.valid?

      metadata = changeset.changes.epistemic_metadata
      assert metadata["should_abstain"] == true
      assert metadata["abstention_threshold"] == 0.3
      assert changeset.changes.confidence < metadata["abstention_threshold"]
    end

    test "confidence intervals validation" do
      attrs = %{
        session_id: Ecto.UUID.generate(),
        inference_type: "intent",
        confidence: 0.75,
        value: %{"intent" => "purchase"},
        source: "intent_analyzer",
        epistemic_metadata: %{
          "confidence_interval" => [0.65, 0.85],
          "margin_of_error" => 0.1
        }
      }

      changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
      assert changeset.valid?

      interval = changeset.changes.epistemic_metadata["confidence_interval"]
      assert length(interval) == 2
      assert hd(interval) <= attrs.confidence
      assert List.last(interval) >= attrs.confidence
    end
  end

  describe "query helpers" do
    setup do
      session_id = Ecto.UUID.generate()

      inferences = [
        %{
          session_id: session_id,
          inference_type: "role",
          confidence: 0.9,
          value: %{"role" => "CTO"},
          source: "role_engine"
        },
        %{
          session_id: session_id,
          inference_type: "intent",
          confidence: 0.7,
          value: %{"intent" => "evaluation"},
          source: "intent_analyzer"
        },
        %{
          session_id: session_id,
          inference_type: "company",
          confidence: 0.95,
          value: %{"company" => "Acme Corp"},
          source: "company_enricher"
        },
        %{
          session_id: Ecto.UUID.generate(),
          inference_type: "role",
          confidence: 0.85,
          value: %{"role" => "Developer"},
          source: "role_engine"
        }
      ]

      for attrs <- inferences do
        %VisitorInference{}
        |> VisitorInference.changeset(attrs)
        |> Repo.insert!()
      end

      {:ok, session_id: session_id}
    end

    test "high_confidence_query/1 filters correctly", %{session_id: _session_id} do
      results =
        VisitorInference.high_confidence_query(0.8)
        |> Repo.all()

      assert length(results) == 3
      assert Enum.all?(results, & &1.confidence >= 0.8)
    end

    test "by_type_query/1 filters by inference type", %{session_id: _session_id} do
      results =
        VisitorInference.by_type_query("role")
        |> Repo.all()

      assert length(results) == 2
      assert Enum.all?(results, & &1.inference_type == "role")
    end

    test "session_inferences_query/1 filters by session", %{session_id: session_id} do
      results =
        VisitorInference.session_inferences_query(session_id)
        |> Repo.all()

      assert length(results) == 3
      assert Enum.all?(results, & &1.session_id == session_id)
    end
  end

  describe "property-based testing" do
    property "confidence always within valid range" do
      check all confidence <- float(min: 0.0, max: 1.0),
                type <- member_of(["role", "intent", "company", "behavior", "engagement"]),
                source <- string(:alphanumeric, min_length: 1) do

        attrs = %{
          session_id: Ecto.UUID.generate(),
          inference_type: type,
          confidence: confidence,
          value: %{"data" => "test"},
          source: source
        }

        changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
        assert changeset.valid?
        assert changeset.changes.confidence >= 0.0
        assert changeset.changes.confidence <= 1.0
      end
    end

    property "epistemic uncertainty inversely related to confidence" do
      check all confidence <- float(min: 0.1, max: 1.0) do
        uncertainty = 1.0 - confidence

        attrs = %{
          session_id: Ecto.UUID.generate(),
          inference_type: "role",
          confidence: confidence,
          value: %{"role" => "test"},
          source: "test",
          epistemic_metadata: %{
            "uncertainty" => uncertainty,
            "confidence" => confidence
          }
        }

        changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
        assert changeset.valid?

        metadata = changeset.changes.epistemic_metadata
        assert_in_delta metadata["uncertainty"], 1.0 - confidence, 0.01
      end
    end

    property "abstention threshold logic is consistent" do
      check all threshold <- float(min: 0.1, max: 0.5),
                confidence <- float(min: 0.0, max: 1.0) do

        should_abstain = confidence < threshold

        attrs = %{
          session_id: Ecto.UUID.generate(),
          inference_type: "intent",
          confidence: confidence,
          value: %{"intent" => "test"},
          source: "test",
          epistemic_metadata: %{
            "abstention_threshold" => threshold,
            "should_abstain" => should_abstain
          }
        }

        changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
        assert changeset.valid?

        metadata = changeset.changes.epistemic_metadata
        assert metadata["should_abstain"] == (confidence < threshold)
      end
    end
  end

  describe "complex reasoning validation" do
    test "stores multi-level reasoning chains" do
      reasoning = %{
        "primary_signals" => %{
          "behavioral" => ["viewed_pricing", "downloaded_whitepaper"],
          "temporal" => ["multiple_sessions", "increasing_engagement"],
          "contextual" => ["business_hours", "corporate_ip"]
        },
        "inference_chain" => [
          %{"step" => 1, "inference" => "interested_visitor", "confidence" => 0.6},
          %{"step" => 2, "inference" => "evaluating_solution", "confidence" => 0.75},
          %{"step" => 3, "inference" => "decision_maker", "confidence" => 0.85}
        ],
        "contradictions" => [],
        "assumptions" => ["valid_session", "genuine_user"]
      }

      attrs = %{
        session_id: Ecto.UUID.generate(),
        inference_type: "intent",
        confidence: 0.85,
        value: %{"intent" => "purchase_evaluation"},
        source: "intent_analyzer",
        reasoning: reasoning
      }

      changeset = VisitorInference.changeset(%VisitorInference{}, attrs)
      assert changeset.valid?
      assert changeset.changes.reasoning == reasoning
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