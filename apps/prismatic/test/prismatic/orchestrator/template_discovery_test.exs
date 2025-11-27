defmodule Prismatic.Orchestrator.TemplateDiscoveryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{TemplateDiscovery, Session}

  describe "suggest_templates/2" do
    test "suggests osint_email template for email investigation" do
      context = %{
        target: "test@example.com",
        investigation_type: :email,
        depth: :comprehensive
      }

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context)

      assert is_list(suggestions)
      assert length(suggestions) > 0

      # First suggestion should be osint_email
      first = hd(suggestions)
      assert first.template == :osint_email
      assert first.score > 0.7
      assert first.confidence > 0.5
    end

    test "suggests osint_domain template for domain investigation" do
      context = %{
        target: "example.com",
        investigation_type: :domain,
        depth: :standard
      }

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context)

      first = hd(suggestions)
      assert first.template == :osint_domain
      assert first.score > 0.7
    end

    test "respects max_suggestions option" do
      context = %{target: "test@example.com", investigation_type: :email}

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context, max_suggestions: 2)

      assert length(suggestions) <= 2
    end

    test "filters by minimum confidence" do
      context = %{target: "test@example.com"}

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context, min_confidence: 0.8)

      Enum.each(suggestions, fn suggestion ->
        assert suggestion.confidence >= 0.8
      end)
    end

    test "includes reasoning when requested" do
      context = %{target: "test@example.com", investigation_type: :email}

      {:ok, suggestions} =
        TemplateDiscovery.suggest_templates(context, include_reasoning: true)

      first = hd(suggestions)
      assert is_binary(first.reasoning)
      assert String.length(first.reasoning) > 0
    end

    test "infers template parameters" do
      context = %{target: "test@example.com", investigation_type: :email, depth: :deep}

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context)

      first = hd(suggestions)
      assert Map.has_key?(first.inferred_params, :target_email)
      assert first.inferred_params.target_email == "test@example.com"
      assert first.inferred_params.depth == :deep
    end
  end

  describe "discover_templates/0" do
    test "discovers all available templates" do
      {:ok, result} = TemplateDiscovery.discover_templates()

      assert is_list(result.templates)
      assert result.total_count == length(result.templates)
      assert result.total_count >= 4
      assert %DateTime{} = result.indexed_at
    end

    test "enhances templates with metadata" do
      {:ok, result} = TemplateDiscovery.discover_templates()

      Enum.each(result.templates, fn template ->
        assert Map.has_key?(template, :tags)
        assert Map.has_key?(template, :use_cases)
        assert Map.has_key?(template, :complexity)
        assert is_list(template.tags)
        assert is_list(template.use_cases)
        assert template.complexity in [:low, :medium, :high]
      end)
    end
  end

  describe "score_template/2" do
    test "scores email template highly for email context" do
      context = %{investigation_type: :email, depth: :comprehensive}

      {:ok, score} = TemplateDiscovery.score_template(:osint_email, context)

      assert score.fitness_score >= 0.7
      assert score.confidence > 0.5
      assert Map.has_key?(score.breakdown, :type_match)
      assert score.breakdown.type_match > 0.9
    end

    test "returns error for invalid template" do
      context = %{investigation_type: :email}

      assert {:error, :template_not_found} =
               TemplateDiscovery.score_template(:nonexistent, context)
    end

    test "provides detailed breakdown" do
      context = %{investigation_type: :domain, depth: :standard}

      {:ok, score} = TemplateDiscovery.score_template(:osint_domain, context)

      assert Map.has_key?(score.breakdown, :type_match)
      assert Map.has_key?(score.breakdown, :param_match)
      assert Map.has_key?(score.breakdown, :complexity_match)
      assert Map.has_key?(score.breakdown, :resource_match)
    end
  end

  describe "infer_parameters/2" do
    test "infers email parameters from context" do
      context = %{target: "user@example.com", depth: :deep}

      {:ok, params} = TemplateDiscovery.infer_parameters(:osint_email, context)

      assert params.target_email == "user@example.com"
      assert params.depth == :deep
      assert Map.has_key?(params, :include_breaches)
    end

    test "infers domain parameters from context" do
      context = %{target: "example.com", include_subdomains: true}

      {:ok, params} = TemplateDiscovery.infer_parameters(:osint_domain, context)

      assert params.target_domain == "example.com"
      assert params.include_subdomains == true
    end

    test "provides defaults for optional parameters" do
      context = %{target: "test@example.com"}

      {:ok, params} = TemplateDiscovery.infer_parameters(:osint_email, context)

      assert params.depth == :standard
      assert params.include_breaches == true
      assert params.include_social == true
    end

    test "removes nil values from inferred params" do
      context = %{investigation_type: :email}

      {:ok, params} = TemplateDiscovery.infer_parameters(:osint_email, context)

      refute Enum.any?(params, fn {_k, v} -> is_nil(v) end)
    end
  end
end
