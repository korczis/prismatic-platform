defmodule PrismaticAgents.Schema.Frontmatter do
  @moduledoc """
  Comprehensive frontmatter schema for agent specifications.

  Defines the structure, validation rules, and metadata standards for all
  agent specification documents in the .claude directory.

  ## Schema Version

  Current: 1.0.0
  Last Updated: 2025-10-31

  ## Usage

      schema = PrismaticAgents.Schema.Frontmatter.agent_schema()
      {:ok, validated} = validate_frontmatter(schema, frontmatter_data)
  """

  @type hierarchy_level :: :L0 | :L1 | :L2 | :L3 | :L4
  @type agent_type ::
          :meta_agent
          | :supreme_coordinator
          | :strategic_command
          | :tactical_command
          | :specialized_agent
  @type status :: :active | :inactive | :development | :deprecated

  @doc """
  Returns the complete agent frontmatter schema.

  ## Schema Structure

  ```yaml
  ---
  # Agent Identity
  agent_id: string (required, unique, kebab-case)
  agent_type: enum (required)
  version: semver (required)
  last_updated: iso8601 (required)

  # Hierarchy & Authority
  hierarchy_level: enum (required)
  command_authority: string (required)
  reports_to: string (optional)
  coordinates_with: [string] (optional)
  delegates_to: [string] (optional)

  # Domain Expertise
  primary_domains: [string] (required)
  secondary_domains: [string] (optional)
  knowledge_areas: [string] (required)

  # Platform Integration
  platform_components: [string] (optional)
  related_patterns: [string] (optional)
  elixir_modules: [string] (optional)

  # Quality Standards
  compliance_requirements: [string] (optional)
  testing_requirements: [string] (optional)
  test_coverage_target: integer (default: 95)

  # Auto-Refinement
  refinement_enabled: boolean (default: true)
  refinement_metrics: [string] (optional)
  refinement_frequency: enum (optional)
  performance_baseline: map (optional)

  # Operational Status
  status: enum (required)
  availability: string (optional)
  response_time_sla: string (optional)
  success_rate: float (optional)

  # Documentation
  specification_file: string (required)
  elixir_implementation: string (optional)
  test_suite: string (optional)
  ---
  ```
  """
  @spec agent_schema() :: map()
  def agent_schema do
    %{
      # Required fields
      required: [
        :agent_id,
        :agent_type,
        :version,
        :last_updated,
        :hierarchy_level,
        :command_authority,
        :primary_domains,
        :knowledge_areas,
        :status,
        :specification_file
      ],
      # Optional fields with defaults
      optional: [
        :reports_to,
        :coordinates_with,
        :delegates_to,
        :secondary_domains,
        :platform_components,
        :related_patterns,
        :elixir_modules,
        :compliance_requirements,
        :testing_requirements,
        :test_coverage_target,
        :refinement_enabled,
        :refinement_metrics,
        :refinement_frequency,
        :performance_baseline,
        :availability,
        :response_time_sla,
        :success_rate,
        :elixir_implementation,
        :test_suite
      ],
      # Field types and validation rules
      fields: %{
        agent_id: %{
          type: :string,
          pattern: ~r/^[a-z0-9]+(-[a-z0-9]+)*$/,
          description: "Unique identifier in kebab-case"
        },
        agent_type: %{
          type: :enum,
          values: [
            :meta_agent,
            :supreme_coordinator,
            :strategic_command,
            :tactical_command,
            :specialized_agent,
            :commando,
            :squad
          ],
          description: "Agent classification"
        },
        version: %{
          type: :semver,
          pattern: ~r/^\d+\.\d+\.\d+$/,
          description: "Semantic version (e.g., 1.0.0)"
        },
        last_updated: %{
          type: :iso8601,
          description: "ISO 8601 timestamp (e.g., 2025-10-31T00:00:00Z)"
        },
        hierarchy_level: %{
          type: :enum,
          values: [:L0, :L1, :L2, :L3, :L4],
          description: "L0=Mendel, L1=Supreme, L2=Strategic, L3=Tactical, L4=Specialized"
        },
        command_authority: %{
          type: :string,
          description: "Scope of decision-making authority"
        },
        reports_to: %{
          type: :string,
          description: "Direct supervisor agent ID"
        },
        coordinates_with: %{
          type: :list,
          item_type: :string,
          description: "Peer agents for coordination"
        },
        delegates_to: %{
          type: :list,
          item_type: :string,
          description: "Subordinate agents"
        },
        primary_domains: %{
          type: :list,
          item_type: :string,
          min_length: 1,
          description: "Primary areas of expertise"
        },
        secondary_domains: %{
          type: :list,
          item_type: :string,
          description: "Secondary areas of expertise"
        },
        knowledge_areas: %{
          type: :list,
          item_type: :string,
          min_length: 1,
          description: "Specific knowledge domains"
        },
        platform_components: %{
          type: :list,
          item_type: :string,
          description: "Platform components this agent interacts with"
        },
        related_patterns: %{
          type: :list,
          item_type: :string,
          description: "Related pattern files"
        },
        elixir_modules: %{
          type: :list,
          item_type: :string,
          description: "Elixir implementation modules"
        },
        compliance_requirements: %{
          type: :list,
          item_type: :string,
          description: "Compliance standards to meet"
        },
        testing_requirements: %{
          type: :list,
          item_type: :string,
          description: "Testing standards to meet"
        },
        test_coverage_target: %{
          type: :integer,
          min: 0,
          max: 100,
          default: 95,
          description: "Target test coverage percentage"
        },
        refinement_enabled: %{
          type: :boolean,
          default: true,
          description: "Enable auto-refinement"
        },
        refinement_metrics: %{
          type: :list,
          item_type: :string,
          description: "Metrics to track for refinement"
        },
        refinement_frequency: %{
          type: :enum,
          values: [:realtime, :hourly, :daily, :weekly, :monthly],
          description: "How often to refine"
        },
        performance_baseline: %{
          type: :map,
          description: "Baseline performance metrics"
        },
        status: %{
          type: :enum,
          values: [:active, :inactive, :development, :deprecated],
          description: "Current operational status"
        },
        availability: %{
          type: :string,
          description: "Availability schedule (e.g., '24/7', 'business-hours')"
        },
        response_time_sla: %{
          type: :string,
          description: "Response time SLA (e.g., '5s', '100ms')"
        },
        success_rate: %{
          type: :float,
          min: 0.0,
          max: 100.0,
          description: "Current success rate percentage"
        },
        specification_file: %{
          type: :string,
          description: "Path to specification markdown file"
        },
        elixir_implementation: %{
          type: :string,
          description: "Path to Elixir implementation file"
        },
        test_suite: %{
          type: :string,
          description: "Path to test suite file"
        }
      }
    }
  end

  @doc """
  Returns the workflow frontmatter schema.
  """
  @spec workflow_schema() :: map()
  def workflow_schema do
    %{
      required: [:workflow_id, :version, :last_updated, :workflow_type, :status],
      optional: [
        :description,
        :agents_involved,
        :phases,
        :success_criteria,
        :refinement_enabled
      ],
      fields: %{
        workflow_id: %{
          type: :string,
          pattern: ~r/^[a-z0-9]+(-[a-z0-9]+)*$/
        },
        version: %{type: :semver},
        last_updated: %{type: :iso8601},
        workflow_type: %{
          type: :enum,
          values: [:development, :deployment, :analysis, :coordination, :custom]
        },
        status: %{
          type: :enum,
          values: [:active, :inactive, :experimental, :deprecated]
        }
      }
    }
  end

  @doc """
  Returns the command frontmatter schema.
  """
  @spec command_schema() :: map()
  def command_schema do
    %{
      required: [:command_name, :version, :last_updated, :agents_required, :status],
      optional: [
        :description,
        :parameters,
        :success_criteria,
        :implementation_file
      ],
      fields: %{
        command_name: %{type: :string},
        version: %{type: :semver},
        last_updated: %{type: :iso8601},
        agents_required: %{type: :list, item_type: :string},
        status: %{
          type: :enum,
          values: [:active, :inactive, :experimental, :deprecated]
        }
      }
    }
  end

  @doc """
  Validates frontmatter data against a schema.

  Returns `{:ok, validated_data}` if validation succeeds with all required fields present
  and properly formatted. Returns `{:error, errors}` with a list of validation error messages
  if validation fails.

  The validator checks:
  - All required fields are present
  - Field types match schema definitions
  - Enum values are valid
  - Patterns (regex) are matched
  - Numeric ranges are respected
  - List lengths meet minimum requirements

  See test suite for comprehensive validation examples.
  """
  @spec validate_frontmatter(map(), map()) :: {:ok, map()} | {:error, [String.t()]}
  def validate_frontmatter(schema, frontmatter) do
    errors =
      []
      |> validate_required_fields(schema, frontmatter)
      |> validate_field_types(schema, frontmatter)
      |> validate_field_values(schema, frontmatter)

    case errors do
      [] -> {:ok, apply_defaults(schema, frontmatter)}
      errors -> {:error, errors}
    end
  end

  # Private functions

  defp validate_required_fields(errors, schema, frontmatter) do
    required = Map.get(schema, :required) || []

    missing =
      Enum.filter(required, fn field ->
        not Map.has_key?(frontmatter, field) and not Map.has_key?(frontmatter, to_string(field))
      end)

    Enum.reduce(missing, errors, fn field, acc ->
      ["Missing required field: #{field}" | acc]
    end)
  end

  defp validate_field_types(errors, schema, frontmatter) do
    fields = Map.get(schema, :fields, %{})

    Enum.reduce(frontmatter, errors, fn {key, value}, acc ->
      field_key = to_atom_safe(key)
      field_schema = Map.get(fields, field_key)

      if field_schema do
        validate_type(field_schema, key, value, acc)
      else
        acc
      end
    end)
  end

  defp validate_field_values(errors, schema, frontmatter) do
    fields = Map.get(schema, :fields, %{})

    Enum.reduce(frontmatter, errors, fn {key, value}, acc ->
      field_key = to_atom_safe(key)
      field_schema = Map.get(fields, field_key)

      if field_schema do
        validate_value(field_schema, key, value, acc)
      else
        acc
      end
    end)
  end

  defp validate_type(field_schema, key, value, errors) do
    type = Map.get(field_schema, :type)

    case {type, value} do
      {:string, v} when is_binary(v) -> errors
      {:integer, v} when is_integer(v) -> errors
      {:float, v} when is_float(v) or is_integer(v) -> errors
      {:boolean, v} when is_boolean(v) -> errors
      {:list, v} when is_list(v) -> errors
      {:map, v} when is_map(v) -> errors
      {:enum, _} -> errors
      {:semver, v} when is_binary(v) -> errors
      {:iso8601, v} when is_binary(v) -> errors
      _ -> ["Field '#{key}' has invalid type (expected #{type})" | errors]
    end
  end

  defp validate_value(field_schema, key, value, errors) do
    errors
    |> validate_pattern(field_schema, key, value)
    |> validate_enum(field_schema, key, value)
    |> validate_range(field_schema, key, value)
    |> validate_length(field_schema, key, value)
  end

  defp validate_pattern(errors, field_schema, key, value) do
    case Map.get(field_schema, :pattern) do
      nil ->
        errors

      pattern when is_binary(value) ->
        if Regex.match?(pattern, value) do
          errors
        else
          ["Field '#{key}' does not match required pattern" | errors]
        end

      _ ->
        errors
    end
  end

  defp validate_enum(errors, field_schema, key, value) do
    case Map.get(field_schema, :values) do
      nil ->
        errors

      values ->
        atom_value = to_atom_safe(value)

        if atom_value in values or value in values do
          errors
        else
          ["Field '#{key}' must be one of: #{inspect(values)}" | errors]
        end
    end
  end

  defp validate_range(errors, field_schema, key, value) do
    errors = validate_min(errors, field_schema, key, value)
    validate_max(errors, field_schema, key, value)
  end

  defp validate_min(errors, field_schema, key, value) do
    case {Map.get(field_schema, :min), value} do
      {nil, _} -> errors
      {min, v} when is_number(v) and v >= min -> errors
      {min, _} -> ["Field '#{key}' must be >= #{min}" | errors]
    end
  end

  defp validate_max(errors, field_schema, key, value) do
    case {Map.get(field_schema, :max), value} do
      {nil, _} -> errors
      {max, v} when is_number(v) and v <= max -> errors
      {max, _} -> ["Field '#{key}' must be <= #{max}" | errors]
    end
  end

  defp validate_length(errors, field_schema, key, value) do
    case {Map.get(field_schema, :min_length), value} do
      {nil, _} ->
        errors

      {min_length, v} when is_list(v) ->
        if length(v) >= min_length do
          errors
        else
          ["Field '#{key}' must have at least #{min_length} items" | errors]
        end

      _ ->
        errors
    end
  end

  defp apply_defaults(schema, frontmatter) do
    fields = Map.get(schema, :fields, %{})

    Enum.reduce(fields, frontmatter, fn {key, field_schema}, acc ->
      if Map.has_key?(acc, key) or Map.has_key?(acc, to_string(key)) do
        acc
      else
        case Map.get(field_schema, :default) do
          nil -> acc
          default -> Map.put(acc, key, default)
        end
      end
    end)
  end

  defp to_atom_safe(value) when is_atom(value), do: value

  defp to_atom_safe(value) when is_binary(value) do
    try do
      String.to_existing_atom(value)
    rescue
      ArgumentError -> value
    end
  end

  defp to_atom_safe(value), do: value
end
