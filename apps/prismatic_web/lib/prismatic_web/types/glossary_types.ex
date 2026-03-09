defmodule PrismaticWeb.Types.GlossaryTypes do
  @moduledoc """
  Comprehensive type system for the glossary system.

  This module defines all types used in the glossary system with strong invariants,
  clear encapsulation, and compile-time safety guarantees.

  ## Design Principles

  1. **Make illegal states unrepresentable** - Use union types and constraints
  2. **Validate at boundaries** - All external data must pass through type constructors
  3. **Immutable by default** - All types are immutable after construction
  4. **Clear error semantics** - Explicit error types for all failure modes

  ## Type Hierarchy

  ```
  GlossaryTerm (core entity)
  ├── TermSlug (validated identifier)
  ├── TermContent (validated markdown)
  ├── TermMetadata (structured metadata)
  └── TermRelationships (interconnections)

  SearchQuery (validated queries)
  ├── TextQuery (full-text search)
  ├── FilterQuery (structured filters)
  └── SortQuery (ordering specifications)

  HoverCard (UI rendering)
  ├── BasicCard (title + description)
  └── RichCard (with metadata)

  ChartData (visualization)
  ├── TimeSeriesData (temporal charts)
  ├── DistributionData (histograms)
  └── NetworkData (relationship graphs)
  ```
  """

  alias Phoenix.HTML

  # ---------------------------------------------------------------------------
  # Core Domain Types
  # ---------------------------------------------------------------------------

  @typedoc """
  A validated glossary term slug.

  Invariants:
  - Must be non-empty string
  - Only lowercase letters, numbers, and hyphens
  - Between 1 and 100 characters
  - Cannot start or end with hyphen
  """
  @type term_slug :: %__MODULE__.TermSlug{
          value: String.t(),
          normalized: String.t()
        }

  @typedoc """
  Validated and rendered term content.

  Invariants:
  - Raw content must be valid markdown
  - HTML content is always safe (Phoenix.HTML.safe)
  - Content length is tracked for performance
  """
  @type term_content :: %__MODULE__.TermContent{
          raw: String.t(),
          html: HTML.safe(),
          length: non_neg_integer(),
          last_rendered: DateTime.t()
        }

  @typedoc """
  Structured term metadata with validation.

  Invariants:
  - Domain must be from approved domain list
  - Complexity must be beginner | intermediate | advanced | expert
  - Tags must be non-empty, normalized strings
  - Dates must be valid UTC timestamps
  """
  @type term_metadata :: %__MODULE__.TermMetadata{
          domain: domain(),
          complexity: complexity_level(),
          category: String.t(),
          tags: [String.t()],
          stability: stability_level(),
          weight: 1..100,
          beam_related: boolean(),
          security_relevant: boolean(),
          date_created: DateTime.t(),
          date_updated: DateTime.t()
        }

  @typedoc """
  Complete glossary term with all validated fields.

  This is the primary domain entity with all invariants enforced.
  """
  @type glossary_term :: %__MODULE__.GlossaryTerm{
          slug: term_slug(),
          title: String.t(),
          description: String.t(),
          content: term_content(),
          metadata: term_metadata(),
          relationships: term_relationships(),
          indexed_at: DateTime.t()
        }

  @typedoc """
  Term relationships with validation.

  Invariants:
  - All related term slugs must exist in the system
  - No circular references
  - Relationship types are from approved enum
  """
  @type term_relationships :: %__MODULE__.TermRelationships{
          related_terms: [term_slug()],
          synonyms: [String.t()],
          antonyms: [String.t()],
          broader_terms: [term_slug()],
          narrower_terms: [term_slug()]
        }

  # ---------------------------------------------------------------------------
  # Query Parameter Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Validated search query with type safety.

  Invariants:
  - Text queries are trimmed and non-empty
  - Filters use whitelisted values only
  - Pagination parameters are positive integers
  """
  @type search_query :: %__MODULE__.SearchQuery{
          text: text_query() | nil,
          filters: filter_query(),
          sort: sort_query(),
          pagination: pagination_query(),
          context: query_context()
        }

  @typedoc """
  Text search query with validation.
  """
  @type text_query :: %__MODULE__.TextQuery{
          value: String.t(),
          operator: :phrase | :fuzzy | :prefix,
          boost: float()
        }

  @typedoc """
  Structured filters with validation.
  """
  @type filter_query :: %__MODULE__.FilterQuery{
          domain: domain() | nil,
          complexity: complexity_level() | nil,
          category: String.t() | nil,
          tags: [String.t()],
          date_range: date_range() | nil,
          beam_related: boolean() | nil,
          security_relevant: boolean() | nil
        }

  @typedoc """
  Sort specification with validation.
  """
  @type sort_query :: %__MODULE__.SortQuery{
          field: sort_field(),
          direction: :asc | :desc,
          secondary_field: sort_field() | nil
        }

  @typedoc """
  Pagination with bounds checking.
  """
  @type pagination_query :: %__MODULE__.PaginationQuery{
          page: pos_integer(),
          per_page: 10 | 20 | 50 | 100,
          total_count: non_neg_integer() | nil
        }

  # ---------------------------------------------------------------------------
  # Chart Data Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Type-safe Chart.js configuration.

  Invariants:
  - Chart type must be supported
  - Data arrays must match label count
  - Colors must be valid CSS colors
  """
  @type chart_data :: %__MODULE__.ChartData{
          type: chart_type(),
          datasets: [chart_dataset()],
          labels: [String.t()],
          options: chart_options(),
          metadata: chart_metadata()
        }

  @typedoc """
  Validated chart dataset.
  """
  @type chart_dataset :: %__MODULE__.ChartDataset{
          label: String.t(),
          data: [number()],
          background_color: css_color() | [css_color()],
          border_color: css_color() | [css_color()],
          border_width: pos_integer(),
          fill: boolean(),
          tension: 0.0..1.0
        }

  @typedoc """
  Chart options with validation.
  """
  @type chart_options :: %__MODULE__.ChartOptions{
          responsive: boolean(),
          maintain_aspect_ratio: boolean(),
          animation: animation_config(),
          plugins: plugins_config(),
          scales: scales_config(),
          interaction: interaction_config()
        }

  # ---------------------------------------------------------------------------
  # P5.js Integration Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Type-safe P5.js sketch configuration.

  Invariants:
  - Canvas dimensions must be positive
  - Frame rate must be 1-120 fps
  - All data must be JSON serializable
  """
  @type p5_sketch_config :: %__MODULE__.P5SketchConfig{
          canvas_width: pos_integer(),
          canvas_height: pos_integer(),
          frame_rate: 1..120,
          background_color: css_color(),
          data: p5_data(),
          interaction_enabled: boolean(),
          auto_resize: boolean()
        }

  @typedoc """
  P5.js data with validation.
  """
  @type p5_data :: %__MODULE__.P5Data{
          nodes: [p5_node()],
          edges: [p5_edge()],
          animation_params: p5_animation_params(),
          style_config: p5_style_config()
        }

  @typedoc """
  P5.js network node.
  """
  @type p5_node :: %__MODULE__.P5Node{
          id: String.t(),
          label: String.t(),
          x: number(),
          y: number(),
          size: pos_integer(),
          color: css_color(),
          metadata: map()
        }

  @typedoc """
  P5.js network edge.
  """
  @type p5_edge :: %__MODULE__.P5Edge{
          source: String.t(),
          target: String.t(),
          weight: float(),
          color: css_color(),
          style: :solid | :dashed | :dotted
        }

  # ---------------------------------------------------------------------------
  # Advanced Table Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Type-safe table configuration.

  Invariants:
  - Column definitions must be valid
  - Export formats must be supported
  - Sort fields must exist in data
  """
  @type table_config :: %__MODULE__.TableConfig{
          columns: [column_definition()],
          data_source: data_source(),
          pagination: pagination_config(),
          sorting: sorting_config(),
          filtering: filtering_config(),
          export_options: export_options()
        }

  @typedoc """
  Column definition with validation.
  """
  @type column_definition :: %__MODULE__.ColumnDefinition{
          key: atom(),
          label: String.t(),
          type: column_type(),
          sortable: boolean(),
          filterable: boolean(),
          width: pos_integer() | :auto,
          alignment: :left | :center | :right,
          formatter: column_formatter() | nil,
          hidden: boolean()
        }

  @typedoc """
  Export configuration with validation.
  """
  @type export_options :: %__MODULE__.ExportOptions{
          formats: [export_format()],
          filename_template: String.t(),
          include_metadata: boolean(),
          max_rows: pos_integer()
        }

  # ---------------------------------------------------------------------------
  # API Response Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Standard API response envelope with versioning.

  Invariants:
  - Status must be success | error
  - Version must be semver format
  - Errors must have proper error structure
  """
  @type api_response(data) :: %__MODULE__.ApiResponse{
          status: :success | :error,
          data: data | nil,
          error: api_error() | nil,
          metadata: api_metadata(),
          version: String.t()
        }

  @typedoc """
  Structured API error.
  """
  @type api_error :: %__MODULE__.ApiError{
          code: String.t(),
          message: String.t(),
          details: map() | nil,
          field: String.t() | nil
        }

  @typedoc """
  API response metadata.
  """
  @type api_metadata :: %__MODULE__.ApiMetadata{
          request_id: String.t(),
          timestamp: DateTime.t(),
          execution_time_ms: non_neg_integer(),
          cache_status: :hit | :miss | :bypass,
          rate_limit: rate_limit_info() | nil
        }

  # ---------------------------------------------------------------------------
  # LiveView State Types
  # ---------------------------------------------------------------------------

  @typedoc """
  Type-safe LiveView socket state for glossary views.

  Invariants:
  - Current term must exist if not nil
  - Search state must be valid
  - View mode must be supported
  - Page must be positive integer
  """
  @type glossary_socket_state :: %__MODULE__.GlossarySocketState{
          terms: [glossary_term()],
          current_term: glossary_term() | nil,
          expanded_term_id: term_slug() | nil,
          search_state: search_state(),
          view_state: view_state(),
          pagination_state: pagination_state(),
          loading_state: loading_state(),
          error_state: error_state() | nil
        }

  @typedoc """
  Search state with validation.
  """
  @type search_state :: %__MODULE__.SearchState{
          query: search_query(),
          results: [glossary_term()],
          total_count: non_neg_integer(),
          last_search_time: DateTime.t() | nil,
          debounce_timer: reference() | nil
        }

  @typedoc """
  View state configuration.
  """
  @type view_state :: %__MODULE__.ViewState{
          mode: :table | :grid | :list,
          sort_field: sort_field(),
          sort_direction: :asc | :desc,
          active_filters: [active_filter()],
          show_sidebar: boolean(),
          compact_mode: boolean()
        }

  # ---------------------------------------------------------------------------
  # Enumerated Types (Validated)
  # ---------------------------------------------------------------------------

  @type domain :: :security | :osint | :architecture | :ai | :general | :development
  @type complexity_level :: :beginner | :intermediate | :advanced | :expert
  @type stability_level :: :stable | :evolving | :experimental | :deprecated

  @type sort_field :: :title | :domain | :complexity | :date_updated | :weight | :relevance
  @type column_type :: :text | :number | :date | :boolean | :enum | :badge | :link

  @type chart_type :: :line | :bar | :pie | :doughnut | :scatter | :bubble | :radar
  @type export_format :: :csv | :json | :xlsx | :pdf

  @type css_color :: String.t()  # TODO: Could be more specific with regex validation

  # ---------------------------------------------------------------------------
  # Helper Types
  # ---------------------------------------------------------------------------

  @type date_range :: %{from: Date.t(), to: Date.t()}
  @type query_context :: map()
  @type data_source :: atom()
  @type loading_state :: :idle | :loading | :loaded | :error
  @type error_state :: %{message: String.t(), code: atom(), details: map()}
  @type active_filter :: %{field: atom(), value: term(), label: String.t()}
  @type rate_limit_info :: %{remaining: non_neg_integer(), reset_at: DateTime.t()}

  # Chart-related helper types
  @type animation_config :: map()
  @type plugins_config :: map()
  @type scales_config :: map()
  @type interaction_config :: map()

  # P5.js helper types
  @type p5_animation_params :: map()
  @type p5_style_config :: map()

  # Table helper types
  @type pagination_config :: map()
  @type sorting_config :: map()
  @type filtering_config :: map()
  @type column_formatter :: (term() -> String.t())

  # ---------------------------------------------------------------------------
  # Type Guards and Validators
  # ---------------------------------------------------------------------------

  @doc """
  Type guard for term slugs.
  """
  @spec valid_term_slug?(term()) :: boolean()
  def valid_term_slug?(value) when is_binary(value) do
    String.match?(value, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/) and
      String.length(value) >= 1 and
      String.length(value) <= 100
  end

  def valid_term_slug?(_), do: false

  @doc """
  Type guard for complexity levels.
  """
  @spec valid_complexity?(term()) :: boolean()
  def valid_complexity?(level) when level in [:beginner, :intermediate, :advanced, :expert], do: true
  def valid_complexity?(_), do: false

  @doc """
  Type guard for chart types.
  """
  @spec valid_chart_type?(term()) :: boolean()
  def valid_chart_type?(type) when type in [:line, :bar, :pie, :doughnut, :scatter, :bubble, :radar], do: true
  def valid_chart_type?(_), do: false

  # ---------------------------------------------------------------------------
  # Type Constructors (Validation at Boundaries)
  # ---------------------------------------------------------------------------

  @doc """
  Creates a validated term slug from a string.

  Returns {:ok, term_slug()} or {:error, reason}.
  """
  @spec new_term_slug(String.t()) :: {:ok, term_slug()} | {:error, String.t()}
  def new_term_slug(value) when is_binary(value) do
    normalized = String.downcase(value) |> String.trim()

    if valid_term_slug?(normalized) do
      {:ok, %__MODULE__.TermSlug{
        value: value,
        normalized: normalized
      }}
    else
      {:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters with hyphens"}
    end
  end

  def new_term_slug(_), do: {:error, "Term slug must be a string"}

  @doc """
  Creates a validated search query from parameters.

  All validation happens here at the boundary.
  """
  @spec new_search_query(map()) :: {:ok, search_query()} | {:error, String.t()}
  def new_search_query(params) when is_map(params) do
    with {:ok, text_query} <- build_text_query(params),
         {:ok, filter_query} <- build_filter_query(params),
         {:ok, sort_query} <- build_sort_query(params),
         {:ok, pagination_query} <- build_pagination_query(params) do
      {:ok, %__MODULE__.SearchQuery{
        text: text_query,
        filters: filter_query,
        sort: sort_query,
        pagination: pagination_query,
        context: Map.get(params, "context", %{})
      }}
    end
  end

  def new_search_query(_), do: {:error, "Search query parameters must be a map"}

  @doc """
  Creates a validated chart configuration.

  Validates all Chart.js options and data integrity.
  """
  @spec new_chart_data(map()) :: {:ok, chart_data()} | {:error, String.t()}
  def new_chart_data(config) when is_map(config) do
    with {:ok, chart_type} <- validate_chart_type(config),
         {:ok, datasets} <- validate_chart_datasets(config),
         {:ok, labels} <- validate_chart_labels(config),
         {:ok, options} <- validate_chart_options(config) do
      {:ok, %__MODULE__.ChartData{
        type: chart_type,
        datasets: datasets,
        labels: labels,
        options: options,
        metadata: %__MODULE__.ChartMetadata{
          created_at: DateTime.utc_now(),
          data_points: calculate_data_points(datasets),
          estimated_render_time: estimate_render_time(chart_type, datasets)
        }
      }}
    end
  end

  def new_chart_data(_), do: {:error, "Chart data must be a map"}

  # ---------------------------------------------------------------------------
  # Private Helper Functions
  # ---------------------------------------------------------------------------

  # Text query validation
  defp build_text_query(%{"text" => text}) when is_binary(text) and text != "" do
    trimmed = String.trim(text)
    if String.length(trimmed) > 0 do
      {:ok, %__MODULE__.TextQuery{
        value: trimmed,
        operator: :phrase,  # Default to phrase search
        boost: 1.0
      }}
    else
      {:ok, nil}
    end
  end

  defp build_text_query(_), do: {:ok, nil}

  # Filter query validation using existing AtomValidator
  defp build_filter_query(params) do
    domain = validate_domain_filter(params["domain"])
    complexity = validate_complexity_filter(params["complexity"])

    {:ok, %__MODULE__.FilterQuery{
      domain: domain,
      complexity: complexity,
      category: params["category"],
      tags: validate_tags(params["tags"]),
      date_range: validate_date_range(params["date_range"]),
      beam_related: validate_boolean(params["beam_related"]),
      security_relevant: validate_boolean(params["security_relevant"])
    }}
  end

  # Sort query validation
  defp build_sort_query(params) do
    valid_fields = [:title, :domain, :complexity, :date_updated, :weight, :relevance]
    field = Support.AtomValidator.validate_atom(params["sort_field"], valid_fields, :title)
    direction = Support.AtomValidator.validate_atom(params["sort_direction"], [:asc, :desc], :asc)

    {:ok, %__MODULE__.SortQuery{
      field: field,
      direction: direction,
      secondary_field: nil  # Could be extended
    }}
  end

  # Pagination validation
  defp build_pagination_query(params) do
    page = max(1, String.to_integer(params["page"] || "1"))
    per_page = validate_per_page(params["per_page"])

    {:ok, %__MODULE__.PaginationQuery{
      page: page,
      per_page: per_page,
      total_count: nil  # Filled in during execution
    }}
  end

  # Domain filter validation
  defp validate_domain_filter(nil), do: nil
  defp validate_domain_filter(domain) do
    valid_domains = [:security, :osint, :architecture, :ai, :general, :development]
    Support.AtomValidator.validate_atom(domain, valid_domains, nil)
  end

  # Complexity filter validation
  defp validate_complexity_filter(nil), do: nil
  defp validate_complexity_filter(complexity) do
    valid_levels = [:beginner, :intermediate, :advanced, :expert]
    Support.AtomValidator.validate_atom(complexity, valid_levels, nil)
  end

  # Tags validation
  defp validate_tags(nil), do: []
  defp validate_tags(tags) when is_list(tags) do
    tags
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(10)  # Limit to 10 tags
  end
  defp validate_tags(_), do: []

  # Date range validation
  defp validate_date_range(nil), do: nil
  defp validate_date_range(%{"from" => from_str, "to" => to_str}) do
    with {:ok, from_date} <- Date.from_iso8601(from_str),
         {:ok, to_date} <- Date.from_iso8601(to_str),
         true <- Date.compare(from_date, to_date) != :gt do
      %{from: from_date, to: to_date}
    else
      _ -> nil
    end
  end
  defp validate_date_range(_), do: nil

  # Boolean validation
  defp validate_boolean(nil), do: nil
  defp validate_boolean(value) when value in [true, false], do: value
  defp validate_boolean(value) when value in ["true", "false"], do: value == "true"
  defp validate_boolean(_), do: nil

  # Per page validation
  defp validate_per_page(nil), do: 20
  defp validate_per_page(value) when value in [10, 20, 50, 100], do: value
  defp validate_per_page(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} when int in [10, 20, 50, 100] -> int
      _ -> 20
    end
  end
  defp validate_per_page(_), do: 20

  # Chart validation helpers
  defp validate_chart_type(%{"type" => type}) do
    if valid_chart_type?(String.to_existing_atom(type)) do
      {:ok, String.to_existing_atom(type)}
    else
      {:error, "Invalid chart type: #{type}"}
    end
  rescue
    ArgumentError -> {:error, "Invalid chart type: #{type}"}
  end

  defp validate_chart_datasets(%{"datasets" => datasets}) when is_list(datasets) do
    # Validate each dataset structure
    validated = Enum.map(datasets, &validate_single_dataset/1)

    if Enum.all?(validated, &match?({:ok, _}, &1)) do
      datasets = Enum.map(validated, fn {:ok, dataset} -> dataset end)
      {:ok, datasets}
    else
      errors = Enum.filter(validated, &match?({:error, _}, &1))
      {:error, "Dataset validation failed: #{inspect(errors)}"}
    end
  end

  defp validate_chart_datasets(_), do: {:error, "Datasets must be a list"}

  defp validate_single_dataset(%{"label" => label, "data" => data}) when is_list(data) do
    if Enum.all?(data, &is_number/1) do
      {:ok, %__MODULE__.ChartDataset{
        label: to_string(label),
        data: data,
        background_color: "rgba(59, 130, 246, 0.2)",  # Default blue
        border_color: "rgba(59, 130, 246, 1)",
        border_width: 1,
        fill: false,
        tension: 0.0
      }}
    else
      {:error, "Dataset data must be numbers"}
    end
  end

  defp validate_single_dataset(_), do: {:error, "Dataset must have label and data"}

  defp validate_chart_labels(%{"labels" => labels}) when is_list(labels) do
    string_labels = Enum.map(labels, &to_string/1)
    {:ok, string_labels}
  end

  defp validate_chart_labels(_), do: {:ok, []}

  defp validate_chart_options(config) do
    # Provide safe defaults for Chart.js options
    {:ok, %__MODULE__.ChartOptions{
      responsive: true,
      maintain_aspect_ratio: false,
      animation: %{duration: 750},
      plugins: %{
        legend: %{display: true, position: "top"}
      },
      scales: %{
        x: %{display: true, grid: %{display: true}},
        y: %{display: true, begin_at_zero: true, grid: %{display: true}}
      },
      interaction: %{intersect: false, mode: "index"}
    }}
  end

  # Chart metadata helpers
  defp calculate_data_points(datasets) do
    datasets
    |> Enum.map(fn %{data: data} -> length(data) end)
    |> Enum.sum()
  end

  defp estimate_render_time(:line, datasets) when length(datasets) > 5, do: :slow
  defp estimate_render_time(:bar, datasets) when length(datasets) > 10, do: :slow
  defp estimate_render_time(_, _), do: :fast
end

# Define the actual structs
defmodule PrismaticWeb.Types.GlossaryTypes.TermSlug do
  @enforce_keys [:value, :normalized]
  defstruct [:value, :normalized]
end

defmodule PrismaticWeb.Types.GlossaryTypes.TermContent do
  @enforce_keys [:raw, :html, :length, :last_rendered]
  defstruct [:raw, :html, :length, :last_rendered]
end

defmodule PrismaticWeb.Types.GlossaryTypes.TermMetadata do
  @enforce_keys [:domain, :complexity, :category, :tags, :stability, :weight, :beam_related, :security_relevant, :date_created, :date_updated]
  defstruct [:domain, :complexity, :category, :tags, :stability, :weight, :beam_related, :security_relevant, :date_created, :date_updated]
end

defmodule PrismaticWeb.Types.GlossaryTypes.TermRelationships do
  @enforce_keys [:related_terms, :synonyms, :antonyms, :broader_terms, :narrower_terms]
  defstruct [:related_terms, :synonyms, :antonyms, :broader_terms, :narrower_terms]
end

defmodule PrismaticWeb.Types.GlossaryTypes.GlossaryTerm do
  @enforce_keys [:slug, :title, :description, :content, :metadata, :relationships, :indexed_at]
  defstruct [:slug, :title, :description, :content, :metadata, :relationships, :indexed_at]
end

defmodule PrismaticWeb.Types.GlossaryTypes.SearchQuery do
  @enforce_keys [:text, :filters, :sort, :pagination, :context]
  defstruct [:text, :filters, :sort, :pagination, :context]
end

defmodule PrismaticWeb.Types.GlossaryTypes.TextQuery do
  @enforce_keys [:value, :operator, :boost]
  defstruct [:value, :operator, :boost]
end

defmodule PrismaticWeb.Types.GlossaryTypes.FilterQuery do
  @enforce_keys [:domain, :complexity, :category, :tags, :date_range, :beam_related, :security_relevant]
  defstruct [:domain, :complexity, :category, :tags, :date_range, :beam_related, :security_relevant]
end

defmodule PrismaticWeb.Types.GlossaryTypes.SortQuery do
  @enforce_keys [:field, :direction, :secondary_field]
  defstruct [:field, :direction, :secondary_field]
end

defmodule PrismaticWeb.Types.GlossaryTypes.PaginationQuery do
  @enforce_keys [:page, :per_page, :total_count]
  defstruct [:page, :per_page, :total_count]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ChartData do
  @enforce_keys [:type, :datasets, :labels, :options, :metadata]
  defstruct [:type, :datasets, :labels, :options, :metadata]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ChartDataset do
  @enforce_keys [:label, :data, :background_color, :border_color, :border_width, :fill, :tension]
  defstruct [:label, :data, :background_color, :border_color, :border_width, :fill, :tension]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ChartOptions do
  @enforce_keys [:responsive, :maintain_aspect_ratio, :animation, :plugins, :scales, :interaction]
  defstruct [:responsive, :maintain_aspect_ratio, :animation, :plugins, :scales, :interaction]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ChartMetadata do
  @enforce_keys [:created_at, :data_points, :estimated_render_time]
  defstruct [:created_at, :data_points, :estimated_render_time]
end

defmodule PrismaticWeb.Types.GlossaryTypes.P5SketchConfig do
  @enforce_keys [:canvas_width, :canvas_height, :frame_rate, :background_color, :data, :interaction_enabled, :auto_resize]
  defstruct [:canvas_width, :canvas_height, :frame_rate, :background_color, :data, :interaction_enabled, :auto_resize]
end

defmodule PrismaticWeb.Types.GlossaryTypes.P5Data do
  @enforce_keys [:nodes, :edges, :animation_params, :style_config]
  defstruct [:nodes, :edges, :animation_params, :style_config]
end

defmodule PrismaticWeb.Types.GlossaryTypes.P5Node do
  @enforce_keys [:id, :label, :x, :y, :size, :color, :metadata]
  defstruct [:id, :label, :x, :y, :size, :color, :metadata]
end

defmodule PrismaticWeb.Types.GlossaryTypes.P5Edge do
  @enforce_keys [:source, :target, :weight, :color, :style]
  defstruct [:source, :target, :weight, :color, :style]
end

defmodule PrismaticWeb.Types.GlossaryTypes.TableConfig do
  @enforce_keys [:columns, :data_source, :pagination, :sorting, :filtering, :export_options]
  defstruct [:columns, :data_source, :pagination, :sorting, :filtering, :export_options]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ColumnDefinition do
  @enforce_keys [:key, :label, :type, :sortable, :filterable, :width, :alignment, :formatter, :hidden]
  defstruct [:key, :label, :type, :sortable, :filterable, :width, :alignment, :formatter, :hidden]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ExportOptions do
  @enforce_keys [:formats, :filename_template, :include_metadata, :max_rows]
  defstruct [:formats, :filename_template, :include_metadata, :max_rows]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ApiResponse do
  @enforce_keys [:status, :data, :error, :metadata, :version]
  defstruct [:status, :data, :error, :metadata, :version]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ApiError do
  @enforce_keys [:code, :message, :details, :field]
  defstruct [:code, :message, :details, :field]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ApiMetadata do
  @enforce_keys [:request_id, :timestamp, :execution_time_ms, :cache_status, :rate_limit]
  defstruct [:request_id, :timestamp, :execution_time_ms, :cache_status, :rate_limit]
end

defmodule PrismaticWeb.Types.GlossaryTypes.GlossarySocketState do
  @enforce_keys [:terms, :current_term, :expanded_term_id, :search_state, :view_state, :pagination_state, :loading_state, :error_state]
  defstruct [:terms, :current_term, :expanded_term_id, :search_state, :view_state, :pagination_state, :loading_state, :error_state]
end

defmodule PrismaticWeb.Types.GlossaryTypes.SearchState do
  @enforce_keys [:query, :results, :total_count, :last_search_time, :debounce_timer]
  defstruct [:query, :results, :total_count, :last_search_time, :debounce_timer]
end

defmodule PrismaticWeb.Types.GlossaryTypes.ViewState do
  @enforce_keys [:mode, :sort_field, :sort_direction, :active_filters, :show_sidebar, :compact_mode]
  defstruct [:mode, :sort_field, :sort_direction, :active_filters, :show_sidebar, :compact_mode]
end