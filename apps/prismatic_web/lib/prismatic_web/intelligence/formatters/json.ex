defmodule PrismaticWeb.Intelligence.Formatters.JSON do
  @moduledoc """
  JSON Export Formatter - Generates structured JSON exports for programmatic analysis.

  Optimized for API consumption, data analysis tools, and automated processing.
  Includes complete metadata, searchable content, and structured relationships.
  """

  @spec format(term(), term()) :: term()
  def format(intelligence, opts \\ []) do
    include_content = Keyword.get(opts, :include_content, false)
    max_content_length = Keyword.get(opts, :max_content_length, 1000)
    include_sensitive = Keyword.get(opts, :include_sensitive, false)

    export_data = %{
      metadata: build_metadata(intelligence),
      summary: build_summary(intelligence),
      categories: build_categories(intelligence.categories, include_content, max_content_length, include_sensitive),
      directory_structure: intelligence.directory_structure,
      statistics: build_statistics(intelligence),
      export_info: build_export_info(opts)
    }

    case Jason.encode(export_data, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, error} -> {:error, {:json_encoding_failed, error}}
    end
  end

  defp build_metadata(intelligence) do
    %{
      export_timestamp: DateTime.to_iso8601(intelligence.scan_timestamp),
      platform_version: intelligence.platform_version,
      total_files: intelligence.total_files,
      total_size_bytes: intelligence.total_size_bytes,
      estimated_tokens: intelligence.token_estimate,
      category_count: map_size(intelligence.categories),
      generator: %{
        system: "Archer Supreme Intelligence Export System",
        version: "1.0.0",
        formatter: "JSON"
      }
    }
  end

  defp build_summary(intelligence) do
    category_summary =
      intelligence.categories
      |> Enum.map(fn {category, files} ->
        %{
          category: category,
          file_count: length(files),
          total_size_bytes: files |> Enum.map(& &1.size_bytes) |> Enum.sum(),
          estimated_tokens: files |> Enum.map(& &1.token_estimate) |> Enum.sum(),
          content_types: files |> Enum.map(& &1.content_type) |> Enum.frequencies(),
          sensitive_files: Enum.count(files, & &1.is_sensitive)
        }
      end)
      |> Enum.sort_by(& &1.file_count, :desc)

    %{
      categories: category_summary,
      top_categories_by_size: Enum.take(category_summary, 5),
      content_type_distribution: calculate_content_type_distribution(intelligence),
      security_assessment: build_security_assessment(intelligence)
    }
  end

  defp build_categories(categories, include_content, max_content_length, include_sensitive) do
    Enum.map(categories, fn {category, files} ->
      processed_files =
        files
        |> Enum.map(&process_file(&1, include_content, max_content_length, include_sensitive))
        |> Enum.sort_by(& &1.size_bytes, :desc)

      %{
        category: category,
        description: get_category_description(category),
        file_count: length(files),
        files: processed_files,
        metadata: %{
          total_size_bytes: files |> Enum.map(& &1.size_bytes) |> Enum.sum(),
          average_file_size: calculate_average_file_size(files),
          content_types: files |> Enum.map(& &1.content_type) |> Enum.frequencies(),
          last_modified: get_latest_modification(files),
          sensitive_count: Enum.count(files, & &1.is_sensitive)
        }
      }
    end)
  end

  defp process_file(file, include_content, max_content_length, include_sensitive) do
    base_file = %{
      path: file.path,
      relative_path: file.relative_path,
      basename: file.basename,
      extension: file.extension,
      size_bytes: file.size_bytes,
      modified_at: DateTime.to_iso8601(file.modified_at),
      content_type: file.content_type,
      line_count: file.line_count,
      word_count: file.word_count,
      estimated_tokens: file.token_estimate,
      is_sensitive: file.is_sensitive
    }

    content_field =
      cond do
        file.is_sensitive and not include_sensitive ->
          %{content_preview: "[SENSITIVE CONTENT REDACTED]"}

        include_content and file.content_preview ->
          content = String.slice(file.content_preview, 0, max_content_length)
          truncated = String.length(file.content_preview) > max_content_length

          %{
            content_preview: content,
            content_truncated: truncated
          }

        true ->
          %{}
      end

    Map.merge(base_file, content_field)
  end

  defp build_statistics(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()

    %{
      file_statistics: %{
        total_count: intelligence.total_files,
        by_extension: calculate_extension_distribution(all_files),
        by_content_type: calculate_content_type_distribution(intelligence),
        size_distribution: calculate_size_distribution(all_files)
      },
      content_statistics: %{
        total_tokens: intelligence.token_estimate,
        total_lines: all_files |> Enum.map(& &1.line_count) |> Enum.sum(),
        total_words: all_files |> Enum.map(& &1.word_count) |> Enum.sum(),
        average_tokens_per_file: Float.round(intelligence.token_estimate / intelligence.total_files, 2)
      },
      temporal_statistics: %{
        oldest_file: find_oldest_file(all_files),
        newest_file: find_newest_file(all_files),
        modification_timeline: build_modification_timeline(all_files)
      }
    }
  end

  defp build_export_info(opts) do
    %{
      format: "json",
      options: %{
        include_content: Keyword.get(opts, :include_content, false),
        max_content_length: Keyword.get(opts, :max_content_length, 1000),
        include_sensitive: Keyword.get(opts, :include_sensitive, false)
      },
      export_id: generate_export_id(),
      schema_version: "1.0.0"
    }
  end

  defp build_security_assessment(intelligence) do
    all_files = intelligence.categories |> Map.values() |> List.flatten()
    sensitive_files = Enum.filter(all_files, & &1.is_sensitive)

    %{
      total_files_scanned: length(all_files),
      sensitive_files_detected: length(sensitive_files),
      security_score: calculate_security_score(all_files),
      sensitive_file_distribution: group_sensitive_by_category(intelligence.categories),
      recommendations: generate_security_recommendations(sensitive_files)
    }
  end

  # Helper functions

  defp get_category_description(category) do
    case category do
      :agents -> "Intelligent agent definitions and specifications"
      :reports -> "Tactical and strategic intelligence reports"
      :todos -> "Task tracking and project management artifacts"
      :knowledge -> "Knowledge base and documentation"
      :commands -> "Command definitions and specifications"
      :workflows -> "Process definitions and automation"
      :osint_providers -> "Open source intelligence providers and configurations"
      :monetization -> "Business intelligence and revenue optimization"
      :coordination -> "Multi-agent coordination and orchestration"
      :strategic -> "Strategic planning and high-level decisions"
      :other -> "Miscellaneous intelligence artifacts"
    end
  end

  defp calculate_average_file_size(files) when is_list(files) and files != [] do
    total_size = files |> Enum.map(& &1.size_bytes) |> Enum.sum()
    Float.round(total_size / length(files), 2)
  end

  defp calculate_average_file_size(_files), do: 0

  defp get_latest_modification(files) when is_list(files) and files != [] do
    files
    |> Enum.map(& &1.modified_at)
    |> Enum.max(DateTime)
    |> DateTime.to_iso8601()
  end

  defp get_latest_modification(_files), do: nil

  defp calculate_extension_distribution(files) do
    files
    |> Enum.map(& &1.extension)
    |> Enum.frequencies()
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Map.new()
  end

  defp calculate_content_type_distribution(intelligence) do
    intelligence.categories
    |> Map.values()
    |> List.flatten()
    |> Enum.map(& &1.content_type)
    |> Enum.frequencies()
  end

  defp calculate_size_distribution(files) do
    %{
      "0-1KB" => Enum.count(files, &(&1.size_bytes < 1024)),
      "1KB-10KB" => Enum.count(files, &(&1.size_bytes >= 1024 and &1.size_bytes < 10_240)),
      "10KB-100KB" => Enum.count(files, &(&1.size_bytes >= 10_240 and &1.size_bytes < 102_400)),
      "100KB-1MB" => Enum.count(files, &(&1.size_bytes >= 102_400 and &1.size_bytes < 1_048_576)),
      "1MB+" => Enum.count(files, &(&1.size_bytes >= 1_048_576))
    }
  end

  defp find_oldest_file(files) when is_list(files) and files != [] do
    oldest = Enum.min_by(files, & &1.modified_at, DateTime)

    %{
      path: oldest.relative_path,
      modified_at: DateTime.to_iso8601(oldest.modified_at)
    }
  end

  defp find_oldest_file(_files), do: nil

  defp find_newest_file(files) when is_list(files) and files != [] do
    newest = Enum.max_by(files, & &1.modified_at, DateTime)

    %{
      path: newest.relative_path,
      modified_at: DateTime.to_iso8601(newest.modified_at)
    }
  end

  defp find_newest_file(_files), do: nil

  defp build_modification_timeline(files) do
    files
    |> Enum.group_by(fn file ->
      file.modified_at
      |> DateTime.to_date()
      |> Date.to_iso8601()
    end)
    |> Enum.map(fn {date, date_files} ->
      %{
        date: date,
        file_count: length(date_files),
        total_size: date_files |> Enum.map(& &1.size_bytes) |> Enum.sum()
      }
    end)
    |> Enum.sort_by(& &1.date, :desc)
    # Last 30 days of activity
    |> Enum.take(30)
  end

  defp calculate_security_score(files) do
    total_files = length(files)
    sensitive_files = Enum.count(files, & &1.is_sensitive)

    if total_files > 0 do
      100 - round(sensitive_files / total_files * 100)
    else
      100
    end
  end

  defp group_sensitive_by_category(categories) do
    categories
    |> Enum.map(fn {category, files} ->
      sensitive_count = Enum.count(files, & &1.is_sensitive)
      {category, sensitive_count}
    end)
    |> Enum.filter(fn {_category, count} -> count > 0 end)
    |> Map.new()
  end

  defp generate_security_recommendations(sensitive_files) do
    recommendations = []

    recommendations =
      if sensitive_files == [] do
        recommendations
      else
        ["Review and secure sensitive files before sharing exports" | recommendations]
      end

    recommendations =
      if length(sensitive_files) > 10 do
        ["Consider implementing automated secret scanning" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp generate_export_id do
    16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end
end
