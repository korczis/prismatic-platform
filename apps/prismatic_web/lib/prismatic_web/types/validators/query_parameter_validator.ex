defmodule PrismaticWeb.Types.Validators.QueryParameterValidator do
  @moduledoc """
  Comprehensive validation for query parameters with strong type safety.

  This module provides robust validation for all query parameters used in the
  glossary system, ensuring type safety and preventing injection attacks.

  ## Design Philosophy

  1. **Fail Fast** - Invalid parameters are caught at the boundary
  2. **Clear Error Messages** - Detailed error descriptions for debugging
  3. **Type Safety** - All validated parameters have strong types
  4. **Security First** - Prevents atom exhaustion and injection attacks

  ## Validation Pipeline

  ```
  Raw Parameters (map) → Validate → Transform → Type-Safe Struct
  ```

  Each step validates specific invariants:
  - **Structure**: Required fields present, proper types
  - **Values**: Within allowed ranges, from whitelisted enums
  - **Security**: No malicious input, atom exhaustion protection
  - **Business Logic**: Meets domain-specific constraints

  ## Usage

      # In controllers
      case QueryParameterValidator.validate_search_params(params) do
        {:ok, validated_query} -> search_with_query(validated_query)
        {:error, errors} -> render_error(conn, errors)
      end

      # In LiveViews
      defp handle_search_change(params, socket) do
        case QueryParameterValidator.validate_search_params(params) do
          {:ok, query} -> assign(socket, :search_query, query)
          {:error, errors} -> put_flash(socket, :error, format_errors(errors))
        end
      end
  """

  alias PrismaticWeb.Types.GlossaryTypes
  alias Support.AtomValidator

  # Security whitelists to prevent atom exhaustion
  @valid_domains [:security, :osint, :architecture, :ai, :general, :development, :platform]
  @valid_complexity_levels [:beginner, :intermediate, :advanced, :expert]
  @valid_sort_fields [:title, :domain, :complexity, :date_updated, :weight, :relevance, :created]
  @valid_sort_directions [:asc, :desc]
  @valid_per_page_values [10, 20, 50, 100]
  @valid_export_formats [:csv, :json, :xlsx, :pdf]
  @valid_chart_types [:line, :bar, :pie, :doughnut, :scatter, :bubble, :radar, :area]

  # Constraints for security and performance
  @max_query_length 500
  @max_tags_count 10
  @max_tag_length 50
  @max_page_number 10_000

  @type validation_error :: %{
          field: String.t(),
          message: String.t(),
          value: term(),
          code: atom()
        }

  @type validation_result(type) :: {:ok, type} | {:error, [validation_error()]}

  # ---------------------------------------------------------------------------
  # Search Query Validation
  # ---------------------------------------------------------------------------

  @doc """
  Validates search query parameters with comprehensive type checking.

  ## Parameters Validated

  - `text` - Search query text (optional, max 500 chars)
  - `domain` - Filter by domain (whitelisted atoms)
  - `complexity` - Complexity level filter (whitelisted atoms)
  - `tags` - Tag filters (list, max 10 items, max 50 chars each)
  - `sort_field` - Sort field (whitelisted atoms)
  - `sort_direction` - Sort direction (:asc or :desc)
  - `page` - Page number (positive integer, max 10,000)
  - `per_page` - Items per page (10, 20, 50, or 100)
  - `date_from` - Start date filter (ISO8601 format)
  - `date_to` - End date filter (ISO8601 format)
  - `beam_related` - BEAM ecosystem filter (boolean)
  - `security_relevant` - Security relevance filter (boolean)

  ## Examples

      # Valid search query
      params = %{
        "text" => "actor model",
        "domain" => "architecture",
        "complexity" => "intermediate",
        "sort_field" => "relevance",
        "page" => "1"
      }
      {:ok, query} = validate_search_params(params)

      # Invalid parameters
      params = %{"page" => "invalid"}
      {:error, [%{field: "page", message: "must be a positive integer"}]} = validate_search_params(params)
  """
  @spec validate_search_params(map()) :: validation_result(GlossaryTypes.search_query())
  def validate_search_params(params) when is_map(params) do
    with {:ok, text_query} <- validate_text_query(params),
         {:ok, domain_filter} <- validate_domain_filter(params),
         {:ok, complexity_filter} <- validate_complexity_filter(params),
         {:ok, tags_filter} <- validate_tags_filter(params),
         {:ok, sort_params} <- validate_sort_params(params),
         {:ok, pagination_params} <- validate_pagination_params(params),
         {:ok, date_filters} <- validate_date_filters(params),
         {:ok, boolean_filters} <- validate_boolean_filters(params) do
      search_query = %GlossaryTypes.SearchQuery{
        text: text_query,
        filters: %GlossaryTypes.FilterQuery{
          domain: domain_filter,
          complexity: complexity_filter,
          category: get_safe_string(params, "category"),
          tags: tags_filter,
          date_range: date_filters,
          beam_related: boolean_filters.beam_related,
          security_relevant: boolean_filters.security_relevant
        },
        sort: %GlossaryTypes.SortQuery{
          field: sort_params.field,
          direction: sort_params.direction,
          secondary_field: sort_params.secondary_field
        },
        pagination: %GlossaryTypes.PaginationQuery{
          page: pagination_params.page,
          per_page: pagination_params.per_page,
          total_count: nil
        },
        context: build_query_context(params)
      }

      {:ok, search_query}
    else
      {:error, errors} when is_list(errors) -> {:error, errors}
      {:error, error} -> {:error, [error]}
    end
  end

  def validate_search_params(_), do: {:error, [validation_error("root", "must be a map", nil, :invalid_type)]}

  # ---------------------------------------------------------------------------
  # Chart Data Validation
  # ---------------------------------------------------------------------------

  @doc """
  Validates Chart.js configuration parameters.

  Ensures all chart data is type-safe and prevents XSS through data injection.
  """
  @spec validate_chart_params(map()) :: validation_result(GlossaryTypes.chart_data())
  def validate_chart_params(params) when is_map(params) do
    with {:ok, chart_type} <- validate_chart_type(params),
         {:ok, datasets} <- validate_chart_datasets(params),
         {:ok, labels} <- validate_chart_labels(params),
         {:ok, options} <- validate_chart_options(params) do
      metadata = %GlossaryTypes.ChartMetadata{
        created_at: DateTime.utc_now(),
        data_points: calculate_total_data_points(datasets),
        estimated_render_time: estimate_chart_render_time(chart_type, datasets)
      }

      chart_data = %GlossaryTypes.ChartData{
        type: chart_type,
        datasets: datasets,
        labels: labels,
        options: options,
        metadata: metadata
      }

      {:ok, chart_data}
    end
  end

  def validate_chart_params(_), do: {:error, [validation_error("root", "must be a map", nil, :invalid_type)]}

  # ---------------------------------------------------------------------------
  # P5.js Sketch Validation
  # ---------------------------------------------------------------------------

  @doc """
  Validates P5.js sketch configuration for network visualization.

  Ensures all parameters are safe for JavaScript execution and prevents
  injection of malicious code through data parameters.
  """
  @spec validate_p5_sketch_params(map()) :: validation_result(GlossaryTypes.p5_sketch_config())
  def validate_p5_sketch_params(params) when is_map(params) do
    with {:ok, canvas_dims} <- validate_canvas_dimensions(params),
         {:ok, frame_rate} <- validate_frame_rate(params),
         {:ok, colors} <- validate_color_params(params),
         {:ok, p5_data} <- validate_p5_data(params),
         {:ok, interaction_config} <- validate_interaction_config(params) do
      sketch_config = %GlossaryTypes.P5SketchConfig{
        canvas_width: canvas_dims.width,
        canvas_height: canvas_dims.height,
        frame_rate: frame_rate,
        background_color: colors.background,
        data: p5_data,
        interaction_enabled: interaction_config.enabled,
        auto_resize: interaction_config.auto_resize
      }

      {:ok, sketch_config}
    end
  end

  def validate_p5_sketch_params(_), do: {:error, [validation_error("root", "must be a map", nil, :invalid_type)]}

  # ---------------------------------------------------------------------------
  # Export Parameters Validation
  # ---------------------------------------------------------------------------

  @doc """
  Validates export configuration parameters.

  Ensures export requests are safe and within system limits.
  """
  @spec validate_export_params(map()) :: validation_result(GlossaryTypes.export_options())
  def validate_export_params(params) when is_map(params) do
    with {:ok, formats} <- validate_export_formats(params),
         {:ok, filename} <- validate_filename_template(params),
         {:ok, limits} <- validate_export_limits(params) do
      export_options = %GlossaryTypes.ExportOptions{
        formats: formats,
        filename_template: filename,
        include_metadata: limits.include_metadata,
        max_rows: limits.max_rows
      }

      {:ok, export_options}
    end
  end

  def validate_export_params(_), do: {:error, [validation_error("root", "must be a map", nil, :invalid_type)]}

  # ---------------------------------------------------------------------------
  # Batch Validation
  # ---------------------------------------------------------------------------

  @doc """
  Validates a batch of parameters for bulk operations.

  Useful for bulk import/export operations with proper error aggregation.
  """
  @spec validate_batch_params([map()]) :: {:ok, [term()]} | {:error, [{non_neg_integer(), [validation_error()]}]}
  def validate_batch_params(param_list) when is_list(param_list) do
    indexed_params = Enum.with_index(param_list)

    results =
      Enum.map(indexed_params, fn {params, index} ->
        case validate_search_params(params) do
          {:ok, validated} -> {:ok, validated}
          {:error, errors} -> {:error, {index, errors}}
        end
      end)

    # Separate successes and failures
    {successes, failures} = Enum.split_with(results, &match?({:ok, _}, &1))

    case failures do
      [] ->
        validated = Enum.map(successes, fn {:ok, item} -> item end)
        {:ok, validated}

      errors ->
        error_details = Enum.map(errors, fn {:error, error_info} -> error_info end)
        {:error, error_details}
    end
  end

  def validate_batch_params(_), do: {:error, [{0, [validation_error("root", "must be a list", nil, :invalid_type)]}]}

  # ---------------------------------------------------------------------------
  # Private Validation Helpers
  # ---------------------------------------------------------------------------

  # Text query validation with length and content checks
  defp validate_text_query(%{"text" => text}) when is_binary(text) do
    trimmed = String.trim(text)

    cond do
      trimmed == "" ->
        {:ok, nil}

      String.length(trimmed) > @max_query_length ->
        {:error, validation_error("text", "must be #{@max_query_length} characters or less", text, :too_long)}

      contains_suspicious_patterns?(trimmed) ->
        {:error, validation_error("text", "contains potentially malicious content", text, :security_violation)}

      true ->
        {:ok,
         %GlossaryTypes.TextQuery{
           value: trimmed,
           # Default, could be enhanced
           operator: :phrase,
           boost: 1.0
         }}
    end
  end

  defp validate_text_query(%{"text" => _}),
    do: {:error, validation_error("text", "must be a string", nil, :invalid_type)}

  defp validate_text_query(_), do: {:ok, nil}

  # Domain filter validation using AtomValidator
  defp validate_domain_filter(%{"domain" => domain}) when is_binary(domain) and domain != "" do
    case AtomValidator.validate_atom(domain, @valid_domains) do
      {:ok, atom} ->
        {:ok, atom}

      {:error, _} ->
        {:error, validation_error("domain", "must be one of: #{inspect(@valid_domains)}", domain, :invalid_enum)}
    end
  end

  defp validate_domain_filter(%{"domain" => _}),
    do: {:error, validation_error("domain", "must be a non-empty string", nil, :invalid_type)}

  defp validate_domain_filter(_), do: {:ok, nil}

  # Complexity filter validation
  defp validate_complexity_filter(%{"complexity" => complexity}) when is_binary(complexity) and complexity != "" do
    case AtomValidator.validate_atom(complexity, @valid_complexity_levels) do
      {:ok, atom} ->
        {:ok, atom}

      {:error, _} ->
        {:error,
         validation_error(
           "complexity",
           "must be one of: #{inspect(@valid_complexity_levels)}",
           complexity,
           :invalid_enum
         )}
    end
  end

  defp validate_complexity_filter(%{"complexity" => _}),
    do: {:error, validation_error("complexity", "must be a non-empty string", nil, :invalid_type)}

  defp validate_complexity_filter(_), do: {:ok, nil}

  # Tags filter validation with sanitization
  defp validate_tags_filter(%{"tags" => tags}) when is_list(tags) do
    if length(tags) > @max_tags_count do
      {:error, validation_error("tags", "cannot have more than #{@max_tags_count} tags", tags, :too_many)}
    else
      sanitized_tags =
        tags
        |> Enum.map(&sanitize_tag/1)
        |> Enum.filter(&valid_tag?/1)
        |> Enum.take(@max_tags_count)

      {:ok, sanitized_tags}
    end
  end

  defp validate_tags_filter(%{"tags" => _}),
    do: {:error, validation_error("tags", "must be a list", nil, :invalid_type)}

  defp validate_tags_filter(_), do: {:ok, []}

  # Sort parameters validation
  defp validate_sort_params(params) do
    with {:ok, field} <- validate_sort_field(params),
         {:ok, direction} <- validate_sort_direction(params) do
      {:ok,
       %{
         field: field,
         direction: direction,
         # Could be extended
         secondary_field: nil
       }}
    end
  end

  defp validate_sort_field(%{"sort_field" => field}) when is_binary(field) do
    case AtomValidator.validate_atom(field, @valid_sort_fields) do
      {:ok, atom} ->
        {:ok, atom}

      {:error, _} ->
        {:error, validation_error("sort_field", "must be one of: #{inspect(@valid_sort_fields)}", field, :invalid_enum)}
    end
  end

  # Default
  defp validate_sort_field(_), do: {:ok, :title}

  defp validate_sort_direction(%{"sort_direction" => direction}) when is_binary(direction) do
    case AtomValidator.validate_atom(direction, @valid_sort_directions) do
      {:ok, atom} -> {:ok, atom}
      {:error, _} -> {:error, validation_error("sort_direction", "must be 'asc' or 'desc'", direction, :invalid_enum)}
    end
  end

  # Default
  defp validate_sort_direction(_), do: {:ok, :asc}

  # Pagination validation with bounds checking
  defp validate_pagination_params(params) do
    with {:ok, page} <- validate_page_number(params),
         {:ok, per_page} <- validate_per_page(params) do
      {:ok, %{page: page, per_page: per_page}}
    end
  end

  defp validate_page_number(%{"page" => page}) when is_binary(page) do
    case Integer.parse(page) do
      {num, ""} when num >= 1 and num <= @max_page_number ->
        {:ok, num}

      {num, ""} when num < 1 ->
        {:error, validation_error("page", "must be a positive integer", page, :out_of_range)}

      {num, ""} when num > @max_page_number ->
        {:error, validation_error("page", "cannot exceed #{@max_page_number}", page, :out_of_range)}

      _ ->
        {:error, validation_error("page", "must be a valid integer", page, :invalid_format)}
    end
  end

  defp validate_page_number(%{"page" => page}) when is_integer(page) and page >= 1 and page <= @max_page_number,
    do: {:ok, page}

  defp validate_page_number(%{"page" => _}),
    do: {:error, validation_error("page", "must be a positive integer", nil, :invalid_type)}

  # Default
  defp validate_page_number(_), do: {:ok, 1}

  defp validate_per_page(%{"per_page" => per_page}) when is_binary(per_page) do
    case Integer.parse(per_page) do
      {num, ""} when num in @valid_per_page_values ->
        {:ok, num}

      _ ->
        {:error,
         validation_error("per_page", "must be one of: #{inspect(@valid_per_page_values)}", per_page, :invalid_enum)}
    end
  end

  defp validate_per_page(%{"per_page" => per_page}) when per_page in @valid_per_page_values, do: {:ok, per_page}

  defp validate_per_page(%{"per_page" => _}),
    do: {:error, validation_error("per_page", "must be one of: #{inspect(@valid_per_page_values)}", nil, :invalid_enum)}

  # Default
  defp validate_per_page(_), do: {:ok, 20}

  # Date filters validation
  defp validate_date_filters(params) do
    with {:ok, date_from} <- validate_date_param(params, "date_from"),
         {:ok, date_to} <- validate_date_param(params, "date_to") do
      validate_date_range_logic(date_from, date_to)
    end
  end

  defp validate_date_param(params, key) do
    case Map.get(params, key) do
      nil ->
        {:ok, nil}

      date_str when is_binary(date_str) ->
        case Date.from_iso8601(date_str) do
          {:ok, date} ->
            {:ok, date}

          {:error, _} ->
            {:error, validation_error(key, "must be a valid ISO8601 date (YYYY-MM-DD)", date_str, :invalid_format)}
        end

      _ ->
        {:error, validation_error(key, "must be a string", nil, :invalid_type)}
    end
  end

  defp validate_date_range_logic(nil, nil), do: {:ok, nil}

  defp validate_date_range_logic(from_date, to_date) when not is_nil(from_date) and not is_nil(to_date) do
    if Date.after?(from_date, to_date) do
      {:error,
       validation_error(
         "date_range",
         "date_from cannot be after date_to",
         %{from: from_date, to: to_date},
         :invalid_range
       )}
    else
      {:ok, %{from: from_date, to: to_date}}
    end
  end

  defp validate_date_range_logic(from_date, nil) when not is_nil(from_date), do: {:ok, %{from: from_date, to: nil}}
  defp validate_date_range_logic(nil, to_date) when not is_nil(to_date), do: {:ok, %{from: nil, to: to_date}}

  # Boolean filters validation
  defp validate_boolean_filters(params) do
    with {:ok, beam_related} <- validate_boolean_param(params, "beam_related"),
         {:ok, security_relevant} <- validate_boolean_param(params, "security_relevant") do
      {:ok, %{beam_related: beam_related, security_relevant: security_relevant}}
    end
  end

  defp validate_boolean_param(params, key) do
    case Map.get(params, key) do
      nil -> {:ok, nil}
      value when value in [true, false] -> {:ok, value}
      value when value in ["true", "false"] -> {:ok, value == "true"}
      value when value in ["1", "0"] -> {:ok, value == "1"}
      _ -> {:error, validation_error(key, "must be a boolean value", nil, :invalid_type)}
    end
  end

  # Chart validation helpers
  defp validate_chart_type(%{"type" => type}) when is_binary(type) do
    case AtomValidator.validate_atom(type, @valid_chart_types) do
      {:ok, atom} ->
        {:ok, atom}

      {:error, _} ->
        {:error, validation_error("type", "must be one of: #{inspect(@valid_chart_types)}", type, :invalid_enum)}
    end
  end

  defp validate_chart_type(_), do: {:error, validation_error("type", "chart type is required", nil, :required)}

  defp validate_chart_datasets(%{"datasets" => datasets}) when is_list(datasets) do
    if length(datasets) == 0 do
      {:error, validation_error("datasets", "at least one dataset is required", datasets, :required)}
    else
      validate_dataset_list(datasets, [])
    end
  end

  defp validate_chart_datasets(_), do: {:error, validation_error("datasets", "datasets are required", nil, :required)}

  defp validate_dataset_list([], acc), do: {:ok, Enum.reverse(acc)}

  defp validate_dataset_list([dataset | rest], acc) do
    case validate_single_chart_dataset(dataset) do
      {:ok, validated} -> validate_dataset_list(rest, [validated | acc])
      {:error, error} -> {:error, error}
    end
  end

  defp validate_single_chart_dataset(%{"label" => label, "data" => data} = dataset) when is_list(data) do
    if Enum.all?(data, &is_number/1) do
      {:ok,
       %GlossaryTypes.ChartDataset{
         label: to_string(label),
         data: data,
         background_color: get_safe_color(dataset, "backgroundColor", "rgba(59, 130, 246, 0.2)"),
         border_color: get_safe_color(dataset, "borderColor", "rgba(59, 130, 246, 1)"),
         border_width: get_safe_integer(dataset, "borderWidth", 1),
         fill: get_safe_boolean(dataset, "fill", false),
         tension: get_safe_float(dataset, "tension", 0.0, 0.0, 1.0)
       }}
    else
      {:error, validation_error("datasets", "all data points must be numbers", data, :invalid_type)}
    end
  end

  defp validate_single_chart_dataset(_),
    do: {:error, validation_error("datasets", "each dataset must have label and data", nil, :invalid_structure)}

  defp validate_chart_labels(%{"labels" => labels}) when is_list(labels) do
    string_labels = Enum.map(labels, &to_string/1)
    {:ok, string_labels}
  end

  defp validate_chart_labels(_), do: {:ok, []}

  defp validate_chart_options(params) do
    # Provide secure defaults
    options = %GlossaryTypes.ChartOptions{
      responsive: get_safe_boolean(params, "responsive", true),
      maintain_aspect_ratio: get_safe_boolean(params, "maintainAspectRatio", false),
      animation: %{duration: get_safe_integer(params, "animationDuration", 750)},
      plugins: %{legend: %{display: true, position: "top"}},
      scales: %{
        x: %{display: true, grid: %{display: true}},
        y: %{display: true, beginAtZero: true, grid: %{display: true}}
      },
      interaction: %{intersect: false, mode: "index"}
    }

    {:ok, options}
  end

  # Utility functions
  defp validation_error(field, message, value, code) do
    %{field: field, message: message, value: value, code: code}
  end

  defp get_safe_string(params, key, default \\ "") do
    case Map.get(params, key) do
      value when is_binary(value) -> String.trim(value)
      _ -> default
    end
  end

  defp get_safe_integer(params, key, default, min \\ nil, max \\ nil) do
    case Map.get(params, key) do
      value when is_integer(value) ->
        cond do
          min && value < min -> default
          max && value > max -> default
          true -> value
        end

      value when is_binary(value) ->
        case Integer.parse(value) do
          {int, ""} ->
            cond do
              min && int < min -> default
              max && int > max -> default
              true -> int
            end

          _ ->
            default
        end

      _ ->
        default
    end
  end

  defp get_safe_boolean(params, key, default) do
    case Map.get(params, key) do
      value when is_boolean(value) -> value
      "true" -> true
      "false" -> false
      _ -> default
    end
  end

  defp get_safe_float(params, key, default, min, max) do
    case Map.get(params, key) do
      value when is_float(value) or is_integer(value) ->
        float_val = value / 1

        cond do
          min && float_val < min -> default
          max && float_val > max -> default
          true -> float_val
        end

      value when is_binary(value) ->
        case Float.parse(value) do
          {float, ""} ->
            cond do
              min && float < min -> default
              max && float > max -> default
              true -> float
            end

          _ ->
            default
        end

      _ ->
        default
    end
  end

  defp get_safe_color(params, key, default) do
    case Map.get(params, key) do
      color when is_binary(color) ->
        if valid_css_color?(color), do: color, else: default

      _ ->
        default
    end
  end

  defp valid_css_color?(color) do
    # Basic CSS color validation (could be enhanced)
    String.match?(color, ~r/^(#[0-9a-fA-F]{3,8}|rgba?\([^)]+\)|[a-zA-Z]+)$/)
  end

  defp sanitize_tag(tag) when is_binary(tag) do
    tag
    |> String.trim()
    |> String.downcase()
    |> String.slice(0, @max_tag_length)
  end

  defp sanitize_tag(_), do: ""

  defp valid_tag?(tag) when is_binary(tag) do
    String.length(tag) > 0 and
      String.match?(tag, ~r/^[a-z0-9][a-z0-9_-]*[a-z0-9]$|^[a-z0-9]$/)
  end

  defp valid_tag?(_), do: false

  defp contains_suspicious_patterns?(text) do
    # Basic security checks for common injection patterns
    suspicious_patterns = [
      ~r/<script/i,
      ~r/javascript:/i,
      ~r/on\w+\s*=/i,
      ~r/eval\(/i,
      ~r/expression\(/i
    ]

    Enum.any?(suspicious_patterns, &String.match?(text, &1))
  end

  defp build_query_context(params) do
    %{
      user_agent: Map.get(params, "_user_agent"),
      session_id: Map.get(params, "_session_id"),
      timestamp: DateTime.utc_now(),
      source: Map.get(params, "_source", "web")
    }
  end

  defp calculate_total_data_points(datasets) do
    Enum.reduce(datasets, 0, fn %{data: data}, acc ->
      acc + length(data)
    end)
  end

  defp estimate_chart_render_time(chart_type, datasets) do
    data_points = calculate_total_data_points(datasets)
    dataset_count = length(datasets)

    cond do
      chart_type in [:line, :area] and (data_points > 1000 or dataset_count > 10) -> :slow
      chart_type in [:bar, :scatter] and data_points > 500 -> :slow
      chart_type in [:pie, :doughnut] and data_points > 100 -> :slow
      true -> :fast
    end
  end

  # P5.js validation helpers (pre-built for upcoming P5.js visualization integration)
  defp validate_canvas_dimensions(params) do
    width = get_safe_integer(params, "canvas_width", 800, 100, 4000)
    height = get_safe_integer(params, "canvas_height", 600, 100, 3000)
    {:ok, %{width: width, height: height}}
  end

  defp validate_frame_rate(params) do
    frame_rate = get_safe_integer(params, "frame_rate", 30, 1, 120)
    {:ok, frame_rate}
  end

  defp validate_color_params(params) do
    background = get_safe_color(params, "background_color", "#1f2937")
    {:ok, %{background: background}}
  end

  defp validate_p5_data(_params) do
    # Returns empty P5Data struct; full validation added when P5.js data sources are connected
    {:ok,
     %GlossaryTypes.P5Data{
       nodes: [],
       edges: [],
       animation_params: %{},
       style_config: %{}
     }}
  end

  defp validate_interaction_config(params) do
    {:ok,
     %{
       enabled: get_safe_boolean(params, "interaction_enabled", true),
       auto_resize: get_safe_boolean(params, "auto_resize", true)
     }}
  end

  # Export validation helpers
  defp validate_export_formats(%{"formats" => formats}) when is_list(formats) do
    case AtomValidator.validate_atom_list(formats, @valid_export_formats) do
      {:ok, atoms} ->
        {:ok, atoms}

      {:error, _} ->
        {:error,
         validation_error("formats", "must contain only: #{inspect(@valid_export_formats)}", formats, :invalid_enum)}
    end
  end

  # Default
  defp validate_export_formats(_), do: {:ok, [:csv]}

  defp validate_filename_template(%{"filename_template" => template}) when is_binary(template) do
    # Basic filename sanitization
    sanitized = String.replace(template, ~r/[^\w\-_.]/, "_")
    {:ok, sanitized}
  end

  # Default
  defp validate_filename_template(_), do: {:ok, "glossary_export_{timestamp}"}

  defp validate_export_limits(params) do
    include_metadata = get_safe_boolean(params, "include_metadata", false)
    max_rows = get_safe_integer(params, "max_rows", 1000, 1, 100_000)

    {:ok, %{include_metadata: include_metadata, max_rows: max_rows}}
  end
end
