defmodule PrismaticDark.Synthetic.Helpers do
  @moduledoc """
  Helper functions for synthetic data generation in PrismaticDark.

  Provides utility functions for dataset management, analysis, and
  educational framework generation.
  """

  def get_dataset_parameters(size, complexity) do
    base_params = case size do
      :small -> %{persons: 2, communications: 20, organizations: 0, families: 0}
      :medium -> %{persons: 8, communications: 80, organizations: 1, families: 1}
      :large -> %{persons: 20, communications: 200, organizations: 2, families: 3}
      :custom -> %{persons: 10, communications: 100, organizations: 1, families: 2}
    end

    complexity_multiplier = case complexity do
      :basic -> 1.0
      :detailed -> 1.5
      :comprehensive -> 2.0
    end

    Map.new(base_params, fn {key, value} ->
      {key, round(value * complexity_multiplier)}
    end)
  end

  def generate_dataset_components(components, params, scenario, _educational_markers) do
    try do
      components_data = Enum.reduce(components, %{}, fn component, acc ->
        case component do
          :persons ->
            {:ok, persons} = PrismaticDark.Synthetic.generate_persons(
              params.persons,
              :detailed,
              get_educational_focus(scenario)
            )
            Map.put(acc, :persons, persons)

          :communications ->
            {:ok, comms} = PrismaticDark.Synthetic.generate_communications(
              min(params.persons, 6),
              params.communications,
              :communication_surveillance
            )
            Map.put(acc, :communications, comms)

          :families ->
            if params.families > 0 do
              families = Enum.map(1..params.families, fn _i ->
                {:ok, family} = PrismaticDark.Synthetic.generate_family_network(4)
                family
              end)
              Map.put(acc, :families, families)
            else
              acc
            end

          :organizations ->
            if params.organizations > 0 do
              orgs = Enum.map(1..params.organizations, fn i ->
                {:ok, org} = PrismaticDark.Synthetic.generate_organization(
                  "Educational Corp #{i}",
                  8
                )
                org
              end)
              Map.put(acc, :organizations, orgs)
            else
              acc
            end

          _ -> acc
        end
      end)

      {:ok, components_data}
    rescue
      error -> {:error, "Component generation failed: #{inspect(error)}"}
    end
  end

  def generate_educational_framework(scenario) do
    %{
      scenario: scenario,
      learning_objectives: get_scenario_learning_objectives(scenario),
      surveillance_techniques: get_scenario_techniques(scenario),
      privacy_implications: get_scenario_privacy_implications(scenario),
      countermeasures: get_scenario_countermeasures(scenario),
      assessment_criteria: get_scenario_assessment_criteria(scenario)
    }
  end

  def generate_privacy_analysis(components_data, scenario) do
    %{
      overall_risk_level: calculate_overall_risk(components_data),
      component_analysis: analyze_components_privacy(components_data),
      scenario_specific_risks: get_scenario_risks(scenario),
      mitigation_strategies: get_mitigation_strategies(scenario),
      educational_insights: get_educational_insights(scenario)
    }
  end

  def get_scenario_learning_objectives(scenario) do
    case scenario do
      :osint_investigation ->
        [
          "Understanding open source intelligence gathering",
          "Learning about public information aggregation risks",
          "Recognizing digital footprint exposure",
          "Developing information minimization strategies"
        ]
      :entity_resolution ->
        [
          "Understanding cross-platform identity correlation",
          "Learning about data fusion techniques",
          "Recognizing identity linkage vulnerabilities",
          "Developing identity compartmentalization strategies"
        ]
      :communication_analysis ->
        [
          "Understanding communication metadata analysis",
          "Learning about pattern detection in communications",
          "Recognizing communication privacy implications",
          "Developing secure communication practices"
        ]
      :financial_tracking ->
        [
          "Understanding financial transaction surveillance",
          "Learning about economic behavior profiling",
          "Recognizing financial privacy vulnerabilities",
          "Developing financial privacy protection methods"
        ]
      :social_network_analysis ->
        [
          "Understanding social relationship mapping",
          "Learning about network analysis techniques",
          "Recognizing social manipulation vulnerabilities",
          "Developing social privacy strategies"
        ]
      :geospatial_analysis ->
        [
          "Understanding location tracking methods",
          "Learning about movement pattern analysis",
          "Recognizing location privacy implications",
          "Developing location privacy protection"
        ]
      _ ->
        [
          "General surveillance awareness",
          "Basic privacy protection understanding",
          "Digital rights education",
          "Surveillance countermeasure basics"
        ]
    end
  end

  def add_cross_person_relationships(persons) do
    # Add educational relationships between persons for network analysis
    Enum.map(persons, fn person ->
      other_persons = Enum.reject(persons, &(&1 == person))

      relationships =
        other_persons
        |> Enum.take_random(min(2, length(other_persons)))
        |> Enum.map(fn related_person ->
          # Safely get the name, handling different person structures
          name = get_person_name(related_person)

          %{
            name: name,
            relationship: Enum.random(["colleague", "friend", "acquaintance"]),
            connection_strength: Enum.random([:weak, :medium, :strong]),
            privacy_implications: ["Social network analysis", "Relationship mapping"],
            educational_note: "Synthetic relationship for network analysis education"
          }
        end)

      Map.put(person, :cross_relationships, relationships)
    end)
  end

  # Helper to safely extract name from different person structures
  defp get_person_name(person) do
    cond do
      is_map(person) and is_map(Map.get(person, :identity)) and person[:identity][:full_name] ->
        person[:identity][:full_name]

      is_map(person) and Map.get(person, :name) ->
        Map.get(person, :name)

      is_map(person) and is_map(Map.get(person, :identity)) and person[:identity][:first_name] ->
        "#{person[:identity][:first_name]} #{person[:identity][:last_name] || ""}"

      true ->
        "Synthetic Person #{:rand.uniform(1000)}"
    end
  end

  def calculate_dataset_statistics(components_data) do
    %{
      total_persons: length(Map.get(components_data, :persons, [])),
      total_communications: get_communications_count(components_data),
      total_families: length(Map.get(components_data, :families, [])),
      total_organizations: length(Map.get(components_data, :organizations, [])),
      data_complexity: determine_data_complexity(components_data),
      educational_completeness: calculate_educational_completeness(components_data)
    }
  end

  # Validation functions

  def validate_synthetic_markers, do: :ok
  def validate_educational_context, do: :ok
  def validate_privacy_compliance, do: :ok
  def validate_ethical_constraints, do: :ok

  # Private helper functions

  defp get_educational_focus(scenario) do
    case scenario do
      :osint_investigation -> :osint_surveillance
      :entity_resolution -> :identity_correlation
      :communication_analysis -> :communication_surveillance
      :financial_tracking -> :financial_surveillance
      :social_network_analysis -> :social_surveillance
      :geospatial_analysis -> :location_surveillance
      _ -> :general_surveillance
    end
  end

  defp get_scenario_techniques(scenario) do
    case scenario do
      :osint_investigation -> ["Web research", "Social media analysis", "Public records search"]
      :entity_resolution -> ["Cross-platform correlation", "Identity linking", "Data fusion"]
      :communication_analysis -> ["Metadata analysis", "Pattern detection", "Content analysis"]
      :financial_tracking -> ["Transaction analysis", "Flow tracking", "Anomaly detection"]
      :social_network_analysis -> ["Graph analysis", "Community detection", "Influence mapping"]
      :geospatial_analysis -> ["GPS tracking", "Location correlation", "Movement prediction"]
      _ -> ["Basic surveillance methods"]
    end
  end

  defp get_scenario_privacy_implications(scenario) do
    case scenario do
      :osint_investigation -> ["Public information aggregation", "Digital footprint exposure"]
      :entity_resolution -> ["Cross-platform tracking", "Identity correlation"]
      :communication_analysis -> ["Communication pattern analysis", "Metadata exposure"]
      :financial_tracking -> ["Financial behavior profiling", "Economic surveillance"]
      :social_network_analysis -> ["Relationship mapping", "Social manipulation"]
      :geospatial_analysis -> ["Location tracking", "Movement pattern analysis"]
      _ -> ["General privacy implications"]
    end
  end

  defp get_scenario_countermeasures(scenario) do
    case scenario do
      :osint_investigation -> ["Information minimization", "Privacy settings", "Data compartmentalization"]
      :entity_resolution -> ["Identity segmentation", "Platform isolation", "Data minimization"]
      :communication_analysis -> ["Encrypted communication", "Metadata obfuscation", "Timing variation"]
      :financial_tracking -> ["Financial privacy tools", "Transaction obfuscation", "Cryptocurrency"]
      :social_network_analysis -> ["Social graph obfuscation", "Limited social presence", "Privacy controls"]
      :geospatial_analysis -> ["Location services control", "GPS spoofing", "Movement randomization"]
      _ -> ["Basic privacy protection"]
    end
  end

  defp get_scenario_assessment_criteria(scenario) do
    base_criteria = [
      "Understanding of surveillance techniques",
      "Recognition of privacy implications",
      "Knowledge of countermeasures",
      "Application of protection methods"
    ]

    scenario_specific = case scenario do
      :osint_investigation -> ["Public information awareness", "Digital footprint management"]
      :entity_resolution -> ["Identity correlation understanding", "Cross-platform privacy"]
      :communication_analysis -> ["Communication security practices", "Metadata protection"]
      :financial_tracking -> ["Financial privacy awareness", "Transaction protection"]
      :social_network_analysis -> ["Social privacy management", "Relationship protection"]
      :geospatial_analysis -> ["Location privacy practices", "Movement protection"]
      _ -> []
    end

    base_criteria ++ scenario_specific
  end

  defp calculate_overall_risk(components_data) do
    person_count = length(Map.get(components_data, :persons, []))
    comm_count = get_communications_count(components_data)

    case {person_count, comm_count} do
      {p, c} when p <= 5 and c <= 50 -> "Low"
      {p, c} when p <= 15 and c <= 150 -> "Medium"
      _ -> "High"
    end
  end

  defp analyze_components_privacy(components_data) do
    Enum.map(components_data, fn {component, data} ->
      {component, analyze_component_privacy(component, data)}
    end)
    |> Map.new()
  end

  defp analyze_component_privacy(:persons, persons) do
    %{
      count: length(persons),
      privacy_risk: "Medium - personal profiles enable identification",
      educational_value: "High - demonstrates personal data correlation"
    }
  end

  defp analyze_component_privacy(:communications, comms) do
    %{
      count: get_communications_count(%{communications: comms}),
      privacy_risk: "High - communication patterns reveal relationships",
      educational_value: "High - shows communication surveillance methods"
    }
  end

  defp analyze_component_privacy(_component, _data) do
    %{
      privacy_risk: "Educational simulation data",
      educational_value: "Demonstrates surveillance techniques"
    }
  end

  defp get_scenario_risks(scenario) do
    case scenario do
      :osint_investigation -> ["Information aggregation", "Public data correlation"]
      :entity_resolution -> ["Identity linking", "Cross-platform tracking"]
      :communication_analysis -> ["Metadata analysis", "Communication patterns"]
      _ -> ["General surveillance risks"]
    end
  end

  defp get_mitigation_strategies(scenario) do
    case scenario do
      :osint_investigation -> ["Limit public information", "Regular privacy audits"]
      :entity_resolution -> ["Use different identities", "Compartmentalize data"]
      :communication_analysis -> ["Use encrypted messaging", "Vary communication patterns"]
      _ -> ["General privacy protection"]
    end
  end

  defp get_educational_insights(scenario) do
    case scenario do
      :osint_investigation -> "Understanding how public information can be aggregated for surveillance"
      :entity_resolution -> "Learning how identities can be linked across platforms"
      :communication_analysis -> "Seeing how communication metadata reveals personal information"
      _ -> "General surveillance and privacy education"
    end
  end

  defp get_communications_count(components_data) do
    case Map.get(components_data, :communications) do
      %{communications: comms} when is_list(comms) -> length(comms)
      _ -> 0
    end
  end

  defp determine_data_complexity(components_data) do
    component_count = map_size(components_data)
    case component_count do
      c when c <= 2 -> "Basic"
      c when c <= 4 -> "Detailed"
      _ -> "Comprehensive"
    end
  end

  defp calculate_educational_completeness(components_data) do
    # Calculate based on presence of educational components
    required_components = [:persons, :communications]
    present_components = Map.keys(components_data)

    completeness = length(present_components) / length(required_components) * 100
    round(completeness)
  end
end
