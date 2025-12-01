defmodule PrismaticWeb.Docs.LinkValidator do
  @moduledoc """
  Link validation engine for documentation health checking.

  This module provides comprehensive link validation capabilities including:
  - Internal link validation (files and anchors)
  - External link accessibility checking
  - Cross-reference validation
  - Broken link detection
  - Asset reference validation
  """

  require Logger

  @external_link_timeout 5_000
  @max_concurrent_checks 10

  defstruct [
    :link,
    :type,
    :status,
    :error_reason,
    :response_time,
    :checked_at,
    :source_file,
    :line_number
  ]

  @type t :: %__MODULE__{
          link: String.t(),
          type: :internal | :external | :anchor | :image,
          status: :valid | :broken | :unreachable | :timeout,
          error_reason: String.t() | nil,
          response_time: integer() | nil,
          checked_at: DateTime.t(),
          source_file: String.t(),
          line_number: integer() | nil
        }

  @doc """
  Validate all links in a list of documents.

  ## Parameters
  - `documents` - List of document structs from Scanner
  - `opts` - Validation options

  ## Options
  - `:check_external` - Whether to check external links (default: true)
  - `:timeout` - Timeout for external link checks (default: 5000ms)
  - `:max_concurrent` - Max concurrent external checks (default: 10)

  ## Returns
  - `{:ok, %{results: [%__MODULE__{}], summary: map()}}` on success
  - `{:error, reason}` on failure
  """
  @spec validate_links(list(map()), keyword()) :: {:ok, map()} | {:error, term()}
  def validate_links(documents, opts \\ []) do
    check_external = Keyword.get(opts, :check_external, true)
    timeout = Keyword.get(opts, :timeout, @external_link_timeout)
    max_concurrent = Keyword.get(opts, :max_concurrent, @max_concurrent_checks)

    try do
      # Extract all links from documents
      all_links = extract_all_links(documents)

      # Validate internal links
      internal_results = validate_internal_links(all_links, documents)

      # Validate external links if enabled
      external_results =
        if check_external do
          validate_external_links(all_links, timeout, max_concurrent)
        else
          []
        end

      # Validate anchor links
      anchor_results = validate_anchor_links(all_links, documents)

      # Validate image references
      image_results = validate_image_references(documents)

      all_results = internal_results ++ external_results ++ anchor_results ++ image_results
      summary = generate_validation_summary(all_results)

      result = %{
        results: all_results,
        summary: summary,
        validated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Logger.info("Link validation completed: #{summary.total_links} links checked")
      {:ok, result}
    rescue
      error ->
        Logger.error("Link validation failed: #{inspect(error)}")
        {:error, {:validation_failed, error}}
    end
  end

  @doc """
  Validate a single link and return result.
  """
  @spec validate_single_link(String.t(), String.t(), keyword()) :: {:ok, t()} | {:error, term()}
  def validate_single_link(link, source_file, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @external_link_timeout)

    result = %__MODULE__{
      link: link,
      type: determine_link_type(link),
      source_file: source_file,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    case result.type do
      :external ->
        validate_external_link(result, timeout)

      :internal ->
        validate_internal_link(result, [])

      :anchor ->
        validate_anchor_link(result, "")

      :image ->
        validate_image_link(result)
    end
  end

  # Private functions

  defp extract_all_links(documents) do
    Enum.flat_map(documents, fn doc ->
      # Extract regular links
      regular_links =
        Enum.map(doc.links, fn link ->
          %{
            href: link.href,
            text: link.text,
            type: determine_link_type(link.href),
            source_file: doc.path,
            line_number: link.line
          }
        end)

      # Extract image links
      image_links =
        Enum.map(doc.images, fn image ->
          %{
            href: image.src,
            text: image.alt,
            type: :image,
            source_file: doc.path,
            line_number: image.line
          }
        end)

      regular_links ++ image_links
    end)
  end

  defp validate_internal_links(all_links, documents) do
    # Create a map of all document paths for quick lookup
    doc_paths = MapSet.new(documents, & &1.path)

    all_links
    |> Enum.filter(&(&1.type == :internal))
    |> Enum.map(fn link ->
      target_path = resolve_internal_path(link.href, link.source_file)

      status =
        if MapSet.member?(doc_paths, target_path) do
          :valid
        else
          :broken
        end

      %__MODULE__{
        link: link.href,
        type: :internal,
        status: status,
        error_reason: if(status == :broken, do: "File not found: #{target_path}"),
        source_file: link.source_file,
        line_number: link.line_number,
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp validate_external_links(all_links, timeout, max_concurrent) do
    external_links = Enum.filter(all_links, &(&1.type == :external))

    external_links
    |> Enum.chunk_every(max_concurrent)
    |> Enum.flat_map(fn chunk ->
      chunk
      |> Task.async_stream(
        fn link ->
          result = %__MODULE__{
            link: link.href,
            type: :external,
            source_file: link.source_file,
            line_number: link.line_number,
            checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }

          validate_external_link(result, timeout)
        end,
        timeout: timeout + 1_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} ->
          result

        {:exit, :timeout} ->
          %__MODULE__{
            link: "unknown",
            type: :external,
            status: :timeout,
            error_reason: "Validation timeout",
            checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
      end)
    end)
  end

  defp validate_anchor_links(all_links, documents) do
    # Create a map of document anchors for quick lookup
    doc_anchors =
      Map.new(documents, fn doc ->
        {doc.path, MapSet.new(doc.anchors)}
      end)

    all_links
    |> Enum.filter(&(&1.type == :anchor))
    |> Enum.map(fn link ->
      anchor = String.trim_leading(link.href, "#")
      source_anchors = Map.get(doc_anchors, link.source_file, MapSet.new())

      status =
        if MapSet.member?(source_anchors, anchor) do
          :valid
        else
          :broken
        end

      %__MODULE__{
        link: link.href,
        type: :anchor,
        status: status,
        error_reason: if(status == :broken, do: "Anchor not found: #{anchor}"),
        source_file: link.source_file,
        line_number: link.line_number,
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp validate_image_references(documents) do
    Enum.flat_map(documents, fn doc ->
      Enum.map(doc.images, fn image ->
        result = %__MODULE__{
          link: image.src,
          type: :image,
          source_file: doc.path,
          line_number: image.line,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        validate_image_link(result)
      end)
    end)
  end

  defp validate_external_link(result, timeout) do
    start_time = System.monotonic_time(:millisecond)

    try do
      case Req.head(result.link, connect_timeout: timeout, receive_timeout: timeout) do
        {:ok, %{status: status}} when status in 200..299 ->
          response_time = System.monotonic_time(:millisecond) - start_time
          %{result | status: :valid, response_time: response_time}

        {:ok, %{status: status}} when status in 400..499 ->
          response_time = System.monotonic_time(:millisecond) - start_time
          %{result | status: :broken, error_reason: "HTTP #{status}", response_time: response_time}

        {:ok, %{status: status}} when status in 500..599 ->
          response_time = System.monotonic_time(:millisecond) - start_time
          %{result | status: :unreachable, error_reason: "Server error: HTTP #{status}", response_time: response_time}

        {:error, %{reason: :timeout}} ->
          %{result | status: :timeout, error_reason: "Request timeout"}

        {:error, reason} ->
          %{result | status: :broken, error_reason: "Connection failed: #{inspect(reason)}"}
      end
    rescue
      error ->
        %{result | status: :broken, error_reason: "Validation error: #{inspect(error)}"}
    end
  end

  defp validate_internal_link(result, _documents) do
    target_path = resolve_internal_path(result.link, result.source_file)

    status =
      if File.exists?(target_path) do
        :valid
      else
        :broken
      end

    %{result | status: status, error_reason: if(status == :broken, do: "File not found: #{target_path}")}
  end

  defp validate_anchor_link(result, content) do
    anchor = String.trim_leading(result.link, "#")

    # Check if anchor exists in content
    anchor_exists =
      content
      |> extract_anchors_from_content()
      |> Enum.any?(&(&1 == anchor))

    status = if anchor_exists, do: :valid, else: :broken

    %{result | status: status, error_reason: if(status == :broken, do: "Anchor not found: #{anchor}")}
  end

  defp validate_image_link(result) do
    # For internal images, check if file exists
    if String.starts_with?(result.link, "http") do
      # External image - would need HTTP check
      validate_external_link(result, @external_link_timeout)
    else
      # Internal image
      image_path = resolve_internal_path(result.link, result.source_file)

      status =
        if File.exists?(image_path) do
          :valid
        else
          :broken
        end

      %{result | status: status, error_reason: if(status == :broken, do: "Image not found: #{image_path}")}
    end
  end

  defp resolve_internal_path(href, source_file) do
    source_dir = Path.dirname(source_file)

    cond do
      String.starts_with?(href, "/") ->
        # Absolute path from project root
        Path.join([File.cwd!(), String.trim_leading(href, "/")])

      String.starts_with?(href, "#") ->
        # Anchor link - return source file
        source_file

      true ->
        # Relative path
        href_without_anchor = href |> String.split("#") |> hd()
        [source_dir, href_without_anchor] |> Path.join() |> Path.expand()
    end
  end

  defp extract_anchors_from_content(content) do
    # Extract heading anchors
    heading_anchors =
      ~r/^#+\s+(.+)$/m
      |> Regex.scan(content)
      |> Enum.map(fn [_, heading] ->
        heading
        |> String.downcase()
        |> String.replace(~r/[^\w\s-]/, "")
        |> String.replace(~r/\s+/, "-")
      end)

    # Extract HTML anchors
    html_anchors =
      ~r/<a\s+[^>]*(?:name|id)\s*=\s*["\']([^"\']+)["\'][^>]*>/i
      |> Regex.scan(content)
      |> Enum.map(fn [_, anchor] -> anchor end)

    Enum.uniq(heading_anchors ++ html_anchors)
  end

  defp determine_link_type(href) do
    cond do
      String.starts_with?(href, "#") -> :anchor
      String.starts_with?(href, "http") -> :external
      String.match?(href, ~r/\.(png|jpg|jpeg|gif|svg|webp)$/i) -> :image
      true -> :internal
    end
  end

  defp generate_validation_summary(results) do
    total_links = length(results)
    valid_count = Enum.count(results, &(&1.status == :valid))
    broken_count = Enum.count(results, &(&1.status == :broken))
    unreachable_count = Enum.count(results, &(&1.status == :unreachable))
    timeout_count = Enum.count(results, &(&1.status == :timeout))

    # Group by type
    by_type = Enum.group_by(results, & &1.type)

    %{
      total_links: total_links,
      valid_count: valid_count,
      broken_count: broken_count,
      unreachable_count: unreachable_count,
      timeout_count: timeout_count,
      success_rate: if(total_links > 0, do: Float.round(valid_count / total_links * 100, 1), else: 0.0),
      by_type: %{
        internal: length(Map.get(by_type, :internal, [])),
        external: length(Map.get(by_type, :external, [])),
        anchor: length(Map.get(by_type, :anchor, [])),
        image: length(Map.get(by_type, :image, []))
      }
    }
  end
end
