defmodule PrismaticWeb.Schemas.DecisionCoreSchemasTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.DecisionCoreSchemas

  describe "module loading" do
    test "module loads successfully" do
      assert Code.ensure_loaded?(DecisionCoreSchemas)
    end
  end

  describe "DecisionRequest schema" do
    test "schema is defined with required fields" do
      schema = DecisionCoreSchemas.DecisionRequest.schema()

      assert schema.title == "Decision Request"
      assert schema.type == :object
      assert Map.has_key?(schema.properties, :title)
      assert Map.has_key?(schema.properties, :problem_statement)
      assert :title in schema.required
      assert :problem_statement in schema.required
    end

    test "schema has optional fields" do
      schema = DecisionCoreSchemas.DecisionRequest.schema()

      assert Map.has_key?(schema.properties, :context)
      assert Map.has_key?(schema.properties, :structured_data)
      assert Map.has_key?(schema.properties, :constraints)
      assert Map.has_key?(schema.properties, :source_type)
    end
  end

  describe "DecisionTrace schema" do
    test "schema has all trace components" do
      schema = DecisionCoreSchemas.DecisionTrace.schema()

      assert schema.title == "Decision Trace"
      assert schema.type == :object
      assert Map.has_key?(schema.properties, :input)
      assert Map.has_key?(schema.properties, :hypotheses)
      assert Map.has_key?(schema.properties, :decision)
    end
  end

  describe "OutcomeRequest schema" do
    test "schema has required outcome fields" do
      schema = DecisionCoreSchemas.OutcomeRequest.schema()

      assert schema.title == "Outcome Request"
      assert Map.has_key?(schema.properties, :outcome_label)
      assert Map.has_key?(schema.properties, :success_score)
      assert :outcome_label in schema.required
      assert :success_score in schema.required
    end
  end

  describe "CalibrationSummary schema" do
    test "schema has calibration fields" do
      schema = DecisionCoreSchemas.CalibrationSummary.schema()

      assert schema.title == "Calibration Summary"
      assert Map.has_key?(schema.properties, :total_events)
      assert Map.has_key?(schema.properties, :mean_absolute_error)
      assert Map.has_key?(schema.properties, :mean_delta)
      assert Map.has_key?(schema.properties, :buckets)
    end
  end

  describe "DecisionListItem schema" do
    test "schema has list item fields" do
      schema = DecisionCoreSchemas.DecisionListItem.schema()

      assert schema.title == "Decision List Item"
      assert Map.has_key?(schema.properties, :id)
      assert Map.has_key?(schema.properties, :title)
      assert Map.has_key?(schema.properties, :status)
      assert Map.has_key?(schema.properties, :has_decision)
    end
  end

  describe "HypothesisSummary schema" do
    test "schema has hypothesis fields" do
      schema = DecisionCoreSchemas.HypothesisSummary.schema()

      assert Map.has_key?(schema.properties, :ordinal)
      assert Map.has_key?(schema.properties, :claim)
      assert Map.has_key?(schema.properties, :assumptions)
    end
  end

  describe "EvaluationSummary schema" do
    test "schema has score fields" do
      schema = DecisionCoreSchemas.EvaluationSummary.schema()

      assert Map.has_key?(schema.properties, :confidence_score)
      assert Map.has_key?(schema.properties, :uncertainty_score)
      assert Map.has_key?(schema.properties, :risk_score)
    end
  end

  describe "DecisionSummary schema" do
    test "schema has decision output fields" do
      schema = DecisionCoreSchemas.DecisionSummary.schema()

      assert Map.has_key?(schema.properties, :decision_score)
      assert Map.has_key?(schema.properties, :selection_rationale)
      assert Map.has_key?(schema.properties, :deterministic_fingerprint)
      assert Map.has_key?(schema.properties, :engine_version)
    end
  end

  describe "OutcomeResponse schema" do
    test "schema has outcome and calibration" do
      schema = DecisionCoreSchemas.OutcomeResponse.schema()

      assert Map.has_key?(schema.properties, :outcome)
      assert Map.has_key?(schema.properties, :calibration)
    end
  end
end
