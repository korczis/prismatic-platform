defmodule Prismatic.Orchestrator.ArtifactInvariants do
  @moduledoc """
  Artifact-specific invariant validations for orchestration pipeline.

  Validates artifact integrity, lineage tracking, content validation, and
  ensures artifacts maintain consistency throughout the pipeline.

  ## Invariants Enforced

  1. **Content Integrity** - Artifact content matches declared hash
  2. **Lineage Tracking** - Artifact lineage is complete and valid
  3. **Type Consistency** - Artifact type matches content format
  4. **Size Constraints** - Artifact size within acceptable limits
  5. **Metadata Completeness** - Required metadata fields present

  """

  # Valid artifact types
  @valid_types [
    :osint_data,
    :analysis_result,
    :ir_graph,
    :pvm_program,
    :report,
    :evidence,
    :metadata,
    :trace_log
  ]

  # Default size limits (in bytes)
  @default_size_limits %{
    # 50MB
    osint_data: 50_000_000,
    # 10MB
    analysis_result: 10_000_000,
    # 5MB
    ir_graph: 5_000_000,
    # 1MB
    pvm_program: 1_000_000,
    # 25MB
    report: 25_000_000,
    # 100MB
    evidence: 100_000_000,
    # 1MB
    metadata: 1_000_000,
    # 500MB
    trace_log: 500_000_000
  }

  @doc """
  Validate artifact data against all artifact invariants.
  """
  @spec validate(map(), keyword()) :: :ok | {:error, [map()]}
  def validate(artifact_data, opts \\ []) do
    validations = [
      &validate_artifact_structure/2,
      &validate_artifact_type/2,
      &validate_content_integrity/2,
      &validate_size_constraints/2,
      &validate_lineage_tracking/2,
      &validate_metadata_completeness/2
    ]

    violations =
      Enum.reduce(validations, [], fn validator, acc ->
        case validator.(artifact_data, opts) do
          :ok -> acc
          {:error, new_violations} -> acc ++ new_violations
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # ============================================================================
  # Private Validation Functions
  # ============================================================================

  defp validate_artifact_structure(artifact_data, _opts) do
    required_fields = [:id, :type, :content, :lineage]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(artifact_data, &1))

    case missing_fields do
      [] ->
        :ok

      missing ->
        {:error,
         [
           %{
             type: :missing_required_artifact_fields,
             severity: :critical,
             description: "Artifact missing required fields",
             context: %{
               missing_fields: missing,
               required_fields: required_fields
             },
             suggested_fix: "Add required fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_artifact_type(%{type: type}, _opts) do
    if type in @valid_types do
      :ok
    else
      {:error,
       [
         %{
           type: :invalid_artifact_type,
           severity: :high,
           description: "Artifact has invalid type",
           context: %{
             provided_type: type,
             valid_types: @valid_types
           },
           suggested_fix: "Use one of: #{inspect(@valid_types)}"
         }
       ]}
    end
  end

  defp validate_artifact_type(_artifact_data, _opts) do
    {:error,
     [
       %{
         type: :missing_artifact_type,
         severity: :critical,
         description: "Artifact type is missing",
         context: %{},
         suggested_fix: "Add 'type' field"
       }
     ]}
  end

  defp validate_content_integrity(%{content: content} = artifact_data, _opts) do
    # Calculate content hash and verify against declared hash
    calculated_hash = calculate_content_hash(content)
    declared_hash = Map.get(artifact_data, :content_hash)

    if is_nil(declared_hash) do
      {:error,
       [
         %{
           type: :missing_content_hash,
           severity: :medium,
           description: "Artifact missing content hash",
           context: %{calculated_hash: calculated_hash},
           suggested_fix: "Add content_hash field with SHA256 hash"
         }
       ]}
    else
      if calculated_hash == declared_hash do
        :ok
      else
        {:error,
         [
           %{
             type: :content_hash_mismatch,
             severity: :critical,
             description: "Artifact content hash does not match",
             context: %{
               declared_hash: declared_hash,
               calculated_hash: calculated_hash
             },
             suggested_fix: "Verify content integrity or recalculate hash"
           }
         ]}
      end
    end
  end

  defp validate_content_integrity(_artifact_data, _opts) do
    {:error,
     [
       %{
         type: :missing_artifact_content,
         severity: :critical,
         description: "Artifact content is missing",
         context: %{},
         suggested_fix: "Add 'content' field"
       }
     ]}
  end

  defp validate_size_constraints(%{type: type, content: content}, opts) do
    size_limits = Keyword.get(opts, :size_limits, @default_size_limits)
    content_size = calculate_content_size(content)
    # Default 1MB
    max_size = Map.get(size_limits, type, 1_000_000)

    if content_size <= max_size do
      :ok
    else
      {:error,
       [
         %{
           type: :content_size_exceeded,
           severity: :medium,
           description: "Artifact content exceeds size limit",
           context: %{
             content_size: content_size,
             max_size: max_size,
             artifact_type: type
           },
           suggested_fix: "Reduce content size or compress data"
         }
       ]}
    end
  end

  defp validate_size_constraints(_artifact_data, _opts) do
    # Skip if type or content missing (handled by other validations)
    :ok
  end

  defp validate_lineage_tracking(%{lineage: lineage}, _opts) when is_map(lineage) do
    required_lineage_fields = [:source_job_id, :created_at]
    missing_fields = Enum.reject(required_lineage_fields, &Map.has_key?(lineage, &1))

    case missing_fields do
      [] ->
        :ok

      missing ->
        {:error,
         [
           %{
             type: :incomplete_lineage,
             severity: :medium,
             description: "Artifact lineage missing required fields",
             context: %{
               missing_fields: missing,
               required_fields: required_lineage_fields,
               provided_lineage: lineage
             },
             suggested_fix: "Add missing lineage fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_lineage_tracking(_artifact_data, _opts) do
    {:error,
     [
       %{
         type: :invalid_lineage_format,
         severity: :medium,
         description: "Artifact lineage is not a map",
         context: %{},
         suggested_fix: "Provide lineage as a map with source_job_id and created_at"
       }
     ]}
  end

  defp validate_metadata_completeness(artifact_data, opts) do
    if Keyword.get(opts, :strict, true) do
      recommended_fields = [:description, :confidence_score, :source]
      missing_fields = Enum.reject(recommended_fields, &Map.has_key?(artifact_data, &1))

      if length(missing_fields) > 0 do
        {:error,
         [
           %{
             type: :missing_metadata,
             severity: :low,
             description: "Artifact missing recommended metadata",
             context: %{
               missing_fields: missing_fields,
               recommended_fields: recommended_fields
             },
             suggested_fix: "Add metadata: #{inspect(missing_fields)}"
           }
         ]}
      else
        :ok
      end
    else
      :ok
    end
  end

  # Helper functions
  defp calculate_content_hash(content) do
    content
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp calculate_content_size(content) when is_binary(content) do
    byte_size(content)
  end

  defp calculate_content_size(content) do
    content
    |> :erlang.term_to_binary()
    |> byte_size()
  end
end
