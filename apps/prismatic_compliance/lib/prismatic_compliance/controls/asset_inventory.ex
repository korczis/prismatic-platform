defmodule PrismaticCompliance.Controls.AssetInventory do
  @moduledoc """
  Asset Inventory Maintenance Control Evaluator.

  Evaluates whether critical assets are properly tracked and maintained
  according to NIS2/ZKB requirements. This control checks for:

  - Comprehensive asset inventory
  - Asset classification and categorization
  - Critical asset identification
  - Asset ownership and responsibility
  - Regular inventory updates and reviews

  ## NIS2 Reference

  Article 21(2)(i) - Asset management:
  - Human resources security
  - Access control policies
  - Asset management

  ## ZKB Reference

  Business identity and asset verification requirements.

  ## Evidence Requirements

  - Asset inventory data
  - Asset classification schemes
  - Critical asset designations
  - Ownership assignments

  ## Usage

      {:ok, result} = AssetInventory.evaluate(evidence, opts)

  """

  alias PrismaticCompliance.Schema.Control

  @behaviour PrismaticCompliance.Controls.ControlBehaviour

  @control_id "NIS2-AM-INVENTORY-001"
  @control_name "Asset Inventory Maintenance"

  @impl true
  def control_id, do: @control_id

  @impl true
  def control_name, do: @control_name

  @impl true
  def control_definition do
    Control.new(
      id: @control_id,
      name: @control_name,
      description: """
      Validates asset inventory management including:
      - Comprehensive inventory of IT assets
      - Classification of assets by criticality
      - Identification of critical infrastructure
      - Assignment of asset ownership
      - Regular inventory maintenance and updates
      """,
      evidence_types: [:osint_data, :analysis, :documentation],
      evidence_matchers: [
        %{field: "data.domains", exists: true},
        %{field: "data.assets", exists: true},
        %{field: "data.infrastructure", exists: true}
      ],
      weight: 1.0,
      automation_level: :fully_automated
    )
  end

  @impl true
  @spec evaluate(term(), list()) :: term()
  @doc """
  Executes evaluate.

iex> PrismaticCompliance.Controls.AssetInventory.evaluate("id_1", arg_1)
    result

iex> PrismaticCompliance.Controls.AssetInventory.evaluate("id_2", arg_2)
    result

iex> PrismaticCompliance.Controls.AssetInventory.evaluate("id_3", arg_3)
    result
  """
  def evaluate(evidence, opts \\ []) when is_list(evidence) do
    # Extract asset-related evidence
    asset_evidence = extract_asset_evidence(evidence)

    # Evaluate different aspects
    inventory_score = evaluate_inventory(asset_evidence)
    classification_score = evaluate_classification(asset_evidence)
    critical_score = evaluate_critical_assets(asset_evidence)
    ownership_score = evaluate_ownership(asset_evidence)
    maintenance_score = evaluate_maintenance(asset_evidence)

    # Calculate overall score (weighted average)
    weights = %{
      inventory: 0.25,
      classification: 0.20,
      critical: 0.25,
      ownership: 0.15,
      maintenance: 0.15
    }

    overall_score =
      (inventory_score * weights.inventory +
         classification_score * weights.classification +
         critical_score * weights.critical +
         ownership_score * weights.ownership +
         maintenance_score * weights.maintenance)
      |> Float.round(3)

    # Determine status
    status = determine_compliance_status(overall_score, opts)

    # Identify gaps
    gaps =
      identify_gaps(
        inventory_score,
        classification_score,
        critical_score,
        ownership_score,
        maintenance_score
      )

    # Generate recommendations
    recommendations = generate_recommendations(gaps)

    # Calculate confidence
    confidence = calculate_confidence(asset_evidence, evidence)

    result = %{
      control_id: @control_id,
      control_name: @control_name,
      status: status,
      score: overall_score,
      confidence: confidence,
      evidence: asset_evidence,
      gaps: gaps,
      recommendations: recommendations,
      details: %{
        inventory_score: Float.round(inventory_score, 3),
        classification_score: Float.round(classification_score, 3),
        critical_asset_score: Float.round(critical_score, 3),
        ownership_score: Float.round(ownership_score, 3),
        maintenance_score: Float.round(maintenance_score, 3),
        total_assets: count_assets(asset_evidence),
        critical_assets: count_critical_assets(asset_evidence),
        domains_tracked: count_domains(asset_evidence)
      }
    }

    {:ok, result}
  end

  @impl true
  def required_evidence_types do
    [:osint_data, :analysis, :documentation]
  end

  # Private Functions

  defp extract_asset_evidence(evidence) do
    evidence
    |> Enum.filter(fn ev ->
      has_asset_data?(ev) or
        String.contains?(to_string(ev.agent_id || ""), "asset") or
        String.contains?(to_string(ev.agent_id || ""), "business-intelligence") or
        String.contains?(to_string(ev.agent_id || ""), "infrastructure")
    end)
  end

  defp has_asset_data?(evidence) do
    data = evidence.data || %{}

    Map.has_key?(data, :domains) or
      Map.has_key?(data, :assets) or
      Map.has_key?(data, :infrastructure) or
      Map.has_key?(data, :servers) or
      Map.has_key?(data, :systems) or
      Map.has_key?(data, :ip_addresses) or
      Map.has_key?(data, :certificates)
  end

  defp evaluate_inventory(asset_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        # Check for inventory data
        inventory_data =
          asset_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :assets) or
              Map.has_key?(data, :domains) or
              Map.has_key?(data, :systems) or
              Map.has_key?(data, :infrastructure)
          end)

        case inventory_data do
          [] ->
            0.3

          [_ | _] ->
            # Score based on inventory completeness
            asset_count = count_assets(inventory_data)

            cond do
              asset_count >= 10 -> 1.0
              asset_count >= 5 -> 0.8
              asset_count >= 1 -> 0.6
              true -> 0.3
            end
        end
    end
  end

  defp evaluate_classification(asset_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        classification_data =
          asset_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :asset_classification) or
              Map.has_key?(data, :criticality) or
              Map.has_key?(data, :asset_types)
          end)

        case classification_data do
          [] ->
            # Check if assets have embedded classification
            has_embedded_classification =
              asset_evidence
              |> Enum.any?(fn ev ->
                data = ev.data || %{}
                assets = Map.get(data, :assets, [])

                is_list(assets) and
                  Enum.any?(assets, fn asset ->
                    is_map(asset) and
                      (Map.has_key?(asset, :type) or Map.has_key?(asset, :category))
                  end)
              end)

            if has_embedded_classification, do: 0.5, else: 0.2

          [_ | _] ->
            # Has explicit classification data
            avg_confidence =
              classification_data
              |> Enum.map(& &1.confidence)
              |> then(&(Enum.sum(&1) / max(length(&1), 1)))

            min(0.7 + avg_confidence * 0.3, 1.0)
        end
    end
  end

  defp evaluate_critical_assets(asset_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        critical_data =
          asset_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :critical_assets) or
              Map.has_key?(data, :critical_infrastructure) or
              Map.get(data, :criticality) == :critical
          end)

        case critical_data do
          [] ->
            # Check for implicit critical indicators
            has_implicit_critical =
              asset_evidence
              |> Enum.any?(fn ev ->
                data = ev.data || %{}
                # Domains, certificates, and primary systems are often critical
                Map.has_key?(data, :domains) or Map.has_key?(data, :certificates)
              end)

            if has_implicit_critical, do: 0.4, else: 0.2

          [_ | _] ->
            # Has explicit critical asset identification
            critical_count = count_critical_assets(critical_data)

            cond do
              critical_count >= 5 -> 1.0
              critical_count >= 2 -> 0.8
              critical_count >= 1 -> 0.6
              true -> 0.4
            end
        end
    end
  end

  defp evaluate_ownership(asset_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        ownership_data =
          asset_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :owner) or
              Map.has_key?(data, :responsible_party) or
              Map.has_key?(data, :asset_owner) or
              Map.has_key?(data, :beneficial_owners)
          end)

        case ownership_data do
          [] ->
            # Check for embedded ownership in assets
            has_embedded_ownership =
              asset_evidence
              |> Enum.any?(fn ev ->
                data = ev.data || %{}
                assets = Map.get(data, :assets, [])

                is_list(assets) and
                  Enum.any?(assets, fn asset ->
                    is_map(asset) and Map.has_key?(asset, :owner)
                  end)
              end)

            if has_embedded_ownership, do: 0.5, else: 0.2

          [_ | _] ->
            # Has explicit ownership data
            1.0
        end
    end
  end

  defp evaluate_maintenance(asset_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        maintenance_indicators =
          asset_evidence
          |> Enum.filter(fn ev ->
            data = ev.data || %{}

            Map.has_key?(data, :last_updated) or
              Map.has_key?(data, :last_review) or
              Map.has_key?(data, :inventory_date) or
              ev.timestamp != nil
          end)

        case maintenance_indicators do
          [] ->
            0.3

          [_ | _] ->
            # Check for recent updates
            recent_evidence =
              maintenance_indicators
              |> Enum.filter(fn ev ->
                timestamp = ev.timestamp || get_data_timestamp(ev.data)

                if timestamp do
                  DateTime.diff(DateTime.utc_now(), timestamp, :day) <= 90
                else
                  false
                end
              end)

            case recent_evidence do
              [] ->
                0.4

              [_ | _] ->
                if length(recent_evidence) >= length(maintenance_indicators), do: 1.0, else: 0.7
            end
        end
    end
  end

  defp get_data_timestamp(data) when is_map(data) do
    cond do
      Map.has_key?(data, :last_updated) -> parse_timestamp(data.last_updated)
      Map.has_key?(data, :last_review) -> parse_timestamp(data.last_review)
      Map.has_key?(data, :inventory_date) -> parse_timestamp(data.inventory_date)
      true -> nil
    end
  end

  defp get_data_timestamp(_), do: nil

  defp parse_timestamp(%DateTime{} = dt), do: dt

  defp parse_timestamp(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp parse_timestamp(_), do: nil

  defp determine_compliance_status(score, opts) do
    partial_threshold = Keyword.get(opts, :partial_threshold, 0.3)
    compliant_threshold = Keyword.get(opts, :compliant_threshold, 0.9)

    cond do
      score >= compliant_threshold -> :compliant
      score >= partial_threshold -> :partial
      score > 0 -> :non_compliant
      true -> :not_assessed
    end
  end

  defp identify_gaps(inventory, classification, critical, ownership, maintenance) do
    gaps = []

    gaps =
      if inventory < 0.5,
        do: ["Asset inventory incomplete or not evidenced" | gaps],
        else: gaps

    gaps =
      if classification < 0.5,
        do: ["Asset classification scheme not implemented" | gaps],
        else: gaps

    gaps =
      if critical < 0.5,
        do: ["Critical assets not identified or documented" | gaps],
        else: gaps

    gaps =
      if ownership < 0.5,
        do: ["Asset ownership not assigned or documented" | gaps],
        else: gaps

    gaps =
      if maintenance < 0.5,
        do: ["Asset inventory not regularly maintained" | gaps],
        else: gaps

    Enum.reverse(gaps)
  end

  defp generate_recommendations(gaps) do
    recommendations = []

    recommendations =
      if "Asset inventory incomplete or not evidenced" in gaps do
        ["Create comprehensive asset inventory including all IT infrastructure, systems, and data assets" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Asset classification scheme not implemented" in gaps do
        ["Implement asset classification scheme with categories for type, criticality, and sensitivity" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Critical assets not identified or documented" in gaps do
        ["Identify and document all critical assets essential for service delivery" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Asset ownership not assigned or documented" in gaps do
        ["Assign ownership responsibility for each asset with clear accountability" | recommendations]
      else
        recommendations
      end

    recommendations =
      if "Asset inventory not regularly maintained" in gaps do
        ["Establish quarterly asset inventory review and update procedures" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp calculate_confidence(asset_evidence, _all_evidence) do
    case asset_evidence do
      [] ->
        0.0

      [_ | _] ->
        avg_confidence =
          asset_evidence
          |> Enum.map(& &1.confidence)
          |> then(&(Enum.sum(&1) / max(length(&1), 1)))

        coverage_factor = min(length(asset_evidence) / 3, 1.0)

        Float.round(avg_confidence * coverage_factor, 3)
    end
  end

  defp count_assets(asset_evidence) do
    asset_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      assets = []
      assets = if is_list(Map.get(data, :assets)), do: assets ++ data.assets, else: assets
      assets = if is_list(Map.get(data, :domains)), do: assets ++ data.domains, else: assets
      assets = if is_list(Map.get(data, :systems)), do: assets ++ data.systems, else: assets
      assets = if is_list(Map.get(data, :servers)), do: assets ++ data.servers, else: assets

      assets
    end)
    |> length()
  end

  defp count_critical_assets(asset_evidence) do
    asset_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}

      cond do
        is_list(Map.get(data, :critical_assets)) -> data.critical_assets
        is_list(Map.get(data, :critical_infrastructure)) -> data.critical_infrastructure
        true -> []
      end
    end)
    |> length()
  end

  defp count_domains(asset_evidence) do
    asset_evidence
    |> Enum.flat_map(fn ev ->
      data = ev.data || %{}
      if is_list(Map.get(data, :domains)), do: data.domains, else: []
    end)
    |> length()
  end
end
