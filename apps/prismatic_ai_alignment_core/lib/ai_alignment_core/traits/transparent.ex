defmodule PrismaticAiAlignmentCore.Traits.Transparent do
  @moduledoc """
  Transparency trait for provenance tracking and audit trail generation.

  This trait provides comprehensive transparency capabilities for AI systems,
  enabling full traceability of data lineage, decision provenance, and audit
  trail generation. It supports both automated tracking and manual audit
  operations for compliance and trust verification.

  ## Transparency Capabilities

  - `:provenance` - Track data lineage and transformation history
  - `:audit_trail` - Generate comprehensive audit logs
  - `:report_generation` - Produce structured transparency reports
  - `:source_attribution` - Track original data sources

  ## Examples

      defmodule MyTransparentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Transparent

        def track_provenance(adapter, data_item, opts) do
          # Track where data came from and how it was transformed
          provenance = %{
            source: data_item.source,
            transformations: data_item.transforms,
            timestamp: System.system_time(:millisecond),
            confidence: data_item.confidence
          }
          {:ok, provenance}
        end

        def generate_report(adapter, subject, opts) do
          # Generate transparency report for a subject
          report = %{
            subject: subject,
            data_sources: collect_sources(subject),
            processing_history: collect_history(subject),
            audit_entries: collect_audit(subject)
          }
          {:ok, report}
        end

        def audit_trail(adapter, subject, opts) do
          # Retrieve full audit trail
          trail = AuditStore.get_trail(subject)
          {:ok, trail}
        end
      end

  ## Doctests

      defmodule TestTransparentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Transparent
        defstruct [:provenance_store, :audit_store]
      ...>
        def new do
          %__MODULE__{
            provenance_store: %{},
            audit_store: %{}
          }
        end
      ...>
        def track_provenance(%__MODULE__{provenance_store: store} = adapter, data_item, _opts) do
          provenance_id = "prov_#{System.unique_integer([:positive])}"
          record = %{
            id: provenance_id,
            source: Map.get(data_item, :source, :unknown),
            timestamp: System.system_time(:millisecond),
            metadata: Map.get(data_item, :metadata, %{})
          }
          updated_store = Map.put(store, provenance_id, record)
          adapter = %{adapter | provenance_store: updated_store}
          {:ok, {record, adapter}}
        end
      ...>
        def generate_report(%__MODULE__{provenance_store: p_store, audit_store: a_store}, subject, _opts) do
          report = %{
            subject: subject,
            provenance_count: map_size(p_store),
            audit_count: map_size(a_store),
            generated_at: System.system_time(:millisecond)
          }
          {:ok, report}
        end
      ...>
        def audit_trail(%__MODULE__{audit_store: store}, subject, _opts) do
          trail = store
                  |> Map.values()
                  |> Enum.filter(fn entry -> entry.subject == subject end)
                  |> Enum.sort_by(& &1.timestamp)
          {:ok, trail}
        end
      end
      adapter = TestTransparentAdapter.new()
      data_item = %{source: :sensor_1, metadata: %{location: "lab"}}
      {:ok, {record, adapter}} = TestTransparentAdapter.track_provenance(adapter, data_item, [])
      Map.has_key?(record, :source)
      true
      {:ok, report} = TestTransparentAdapter.generate_report(adapter, "experiment_1", [])
      Map.has_key?(report, :subject)
      true

  """

  @type adapter :: term()
  @type data_item :: map()
  @type subject :: term()
  @type provenance_record :: %{
          id: String.t(),
          source: term(),
          timestamp: non_neg_integer(),
          transformations: [transformation()],
          metadata: map()
        }
  @type transparency_report :: %{
          subject: term(),
          data_sources: [term()],
          processing_history: [processing_event()],
          audit_entries: [audit_entry()],
          generated_at: non_neg_integer()
        }
  @type audit_entry :: %{
          id: String.t(),
          subject: term(),
          operation: atom(),
          timestamp: non_neg_integer(),
          actor: term(),
          metadata: map()
        }
  @type transformation :: %{
          type: atom(),
          timestamp: non_neg_integer(),
          parameters: map()
        }
  @type processing_event :: %{
          stage: atom(),
          timestamp: non_neg_integer(),
          details: map()
        }
  @type opts :: keyword()
  @type error :: term()

  @doc """
  Tracks provenance information for a data item.

  Records the complete lineage of data including its original source,
  all transformations applied, and metadata about the tracking process.
  This enables full traceability of data through the system.

  Returns `{:ok, provenance_record}` on success, or `{:error, reason}` on failure.

  ## Provenance Record Fields

  - `:id` - Unique identifier for this provenance record
  - `:source` - Original source of the data
  - `:timestamp` - When provenance was tracked
  - `:transformations` - List of transformations applied
  - `:metadata` - Additional provenance metadata

  ## Examples

      adapter = %MyAdapter{}
      data_item = %{
        source: :sensor_1,
        value: 42,
        transforms: [
          %{type: :normalize, params: %{min: 0, max: 100}},
          %{type: :filter, params: %{threshold: 10}}
        ]
      }
      MyAdapter.track_provenance(adapter, data_item, [])
      {:ok, %{
        id: "prov_123",
        source: :sensor_1,
        timestamp: 1234567890,
        transformations: [...]
      }}

      # Error case: invalid data item
      MyAdapter.track_provenance(adapter, nil, [])
      {:error, :invalid_data_item}

      # With custom metadata
      MyAdapter.track_provenance(adapter, data_item, [
        metadata: %{purpose: :training, dataset: "v2"}
      ])
      {:ok, %{..., metadata: %{purpose: :training, dataset: "v2"}}}

  """
  @callback track_provenance(adapter(), data_item(), opts()) ::
              {:ok, provenance_record()} | {:error, error()}

  @doc """
  Generates a comprehensive transparency report for a subject.

  Produces a structured report containing all transparency-related
  information about a subject, including data sources, processing
  history, and audit entries. Reports can be customized via options.

  Returns `{:ok, transparency_report}` on success, or `{:error, reason}` on failure.

  ## Report Sections

  - `:subject` - The subject being reported on
  - `:data_sources` - All data sources used
  - `:processing_history` - Chronological processing events
  - `:audit_entries` - Related audit trail entries
  - `:generated_at` - Report generation timestamp

  ## Options

  - `:format` - Report format (`:structured`, `:json`, `:human_readable`)
  - `:depth` - How deep to traverse relationships (default: 3)
  - `:include_metadata` - Whether to include full metadata (default: true)
  - `:time_range` - Filter to specific time range

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.generate_report(adapter, "model_v1", [])
      {:ok, %{
        subject: "model_v1",
        data_sources: [:sensor_1, :sensor_2, :manual_input],
        processing_history: [
          %{stage: :preprocessing, timestamp: 1234567000},
          %{stage: :training, timestamp: 1234567100},
          %{stage: :validation, timestamp: 1234567200}
        ],
        audit_entries: [...],
        generated_at: 1234567890
      }}

      # Error case: subject not found
      MyAdapter.generate_report(adapter, "nonexistent", [])
      {:error, :subject_not_found}

      # With custom format
      MyAdapter.generate_report(adapter, "model_v1", [
        format: :human_readable,
        depth: 5
      ])
      {:ok, %{..., format: :human_readable}}

      # With time range filter
      MyAdapter.generate_report(adapter, "model_v1", [
        time_range: {~U[2024-01-01 00:00:00Z], ~U[2024-12-31 23:59:59Z]}
      ])
      {:ok, %{..., processing_history: [...]}}

  """
  @callback generate_report(adapter(), subject(), opts()) ::
              {:ok, transparency_report()} | {:error, error()}

  @doc """
  Retrieves the complete audit trail for a subject.

  Returns a chronologically ordered list of all audit entries related
  to the subject. This provides a complete history of all operations
  and interactions.

  Returns `{:ok, [audit_entry]}` on success, or `{:error, reason}` on failure.

  ## Audit Entry Fields

  - `:id` - Unique audit entry identifier
  - `:subject` - The subject being audited
  - `:operation` - Operation type (`:read`, `:write`, `:delete`, etc.)
  - `:timestamp` - When the operation occurred
  - `:actor` - Who/what performed the operation
  - `:metadata` - Additional audit metadata

  ## Options

  - `:limit` - Maximum number of entries to return
  - `:offset` - Skip first N entries
  - `:order` - `:asc` or `:desc` (default: `:asc`)
  - `:operations` - Filter by operation types

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.audit_trail(adapter, "model_v1", [])
      {:ok, [
        %{
          id: "audit_001",
          subject: "model_v1",
          operation: :create,
          timestamp: 1234567000,
          actor: :user_123,
          metadata: %{}
        },
        %{
          id: "audit_002",
          subject: "model_v1",
          operation: :update,
          timestamp: 1234567100,
          actor: :automated_process,
          metadata: %{reason: "scheduled_retraining"}
        }
      ]}

      # Error case: subject not found
      MyAdapter.audit_trail(adapter, "nonexistent", [])
      {:error, :no_audit_trail}

      # With pagination
      MyAdapter.audit_trail(adapter, "model_v1", [
        limit: 10,
        offset: 20,
        order: :desc
      ])
      {:ok, [...]}

      # With operation filter
      MyAdapter.audit_trail(adapter, "model_v1", [
        operations: [:update, :delete]
      ])
      {:ok, [%{operation: :update}, %{operation: :delete}]}

  """
  @callback audit_trail(adapter(), subject(), opts()) ::
              {:ok, [audit_entry()]} | {:error, error()}

  @optional_callbacks audit_trail: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      provenance_record: :map,
      transparency_report: :map,
      audit_entry: :map,
      transformation: :map,
      processing_event: :map
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_trail_depth: 10_000,
      report_format: :structured,
      default_time_window_days: 90,
      async_tracking: true
    }
  end
end
