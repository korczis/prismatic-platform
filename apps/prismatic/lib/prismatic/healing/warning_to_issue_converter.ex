defmodule Prismatic.Healing.WarningToIssueConverter do
  @moduledoc """
  Converts runtime warnings to trackable issues for systematic resolution.

  ## Features

  - Groups similar warnings into single issues
  - Priority mapping based on warning category and count
  - Auto-fixable detection for automated resolution
  - Threshold-based issue creation (prevents spam)

  ## Usage

      # Convert single warning to issue
      {:ok, issue} = WarningToIssueConverter.convert_to_issue(warning)

      # Convert batch of warnings
      {:ok, issues} = WarningToIssueConverter.convert_batch(warnings)

      # Check if warning should become issue
      WarningToIssueConverter.should_create_issue?(warning)

  """

  require Logger

  alias Prismatic.Healing.WarningStore
  alias Prismatic.Issues

  # Thresholds for issue creation
  @count_threshold 3
  @immediate_categories [:critical, :security, :memory_leak]
  @high_priority_categories [:performance, :database, :network]

  @type warning :: WarningStore.warning()
  @type issue :: map()

  @doc """
  Converts a warning to an issue if it meets the threshold criteria.
  """
  @spec convert_to_issue(warning()) :: {:ok, issue()} | {:skip, :below_threshold}
  def convert_to_issue(warning) do
    if should_create_issue?(warning) do
      create_issue_from_warning(warning)
    else
      {:skip, :below_threshold}
    end
  end

  @doc """
  Checks if warning meets criteria for issue creation.
  """
  @spec should_create_issue?(warning()) :: boolean()
  def should_create_issue?(warning) do
    category = Map.get(warning, :category, :general)
    count = Map.get(warning, :count, 1)

    # Immediate categories always create issues
    category in @immediate_categories or
      # High count warnings
      count >= @count_threshold or
      # Old unresolved warnings (more than 24 hours)
      warning_age_hours(warning) > 24
  end

  @doc """
  Converts a batch of warnings to issues.
  """
  @spec convert_batch(list(warning())) :: {:ok, list(issue())}
  def convert_batch(warnings) do
    issues =
      warnings
      |> Enum.filter(&should_create_issue?/1)
      |> Enum.map(&create_issue_from_warning/1)
      |> Enum.filter(fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, issue} -> issue end)

    {:ok, issues}
  end

  @doc """
  Process all stored warnings and create issues as needed.
  Called periodically by the healing supervisor.
  """
  @spec process_stored_warnings() :: {:ok, map()}
  def process_stored_warnings do
    # Get warnings that don't have issues yet
    warnings =
      WarningStore.get_warnings_by_status(:new)
      |> Enum.filter(&should_create_issue?/1)

    results =
      Enum.reduce(warnings, %{created: 0, skipped: 0, errors: 0}, fn warning, acc ->
        case create_issue_from_warning(warning) do
          {:ok, _issue} ->
            # Update warning status
            WarningStore.update_warning_status(warning.id, :acknowledged)
            %{acc | created: acc.created + 1}

          {:error, _reason} ->
            %{acc | errors: acc.errors + 1}
        end
      end)

    Logger.info(
      "[WarningToIssueConverter] Processed warnings: #{results.created} issues created, #{results.errors} errors"
    )

    {:ok, results}
  end

  # Private Functions

  defp create_issue_from_warning(warning) do
    issue_params = %{
      title: build_issue_title(warning),
      description: build_issue_description(warning),
      priority: category_to_priority(warning.category),
      labels: build_labels(warning),
      source: "runtime_warning_monitor",
      metadata: %{
        warning_id: Map.get(warning, :id),
        message_hash: Map.get(warning, :message_hash),
        auto_fixable: is_auto_fixable?(warning),
        source_file: Map.get(warning, :source_file),
        source_line: Map.get(warning, :source_line)
      }
    }

    case Issues.create_issue(issue_params) do
      {:ok, issue} ->
        Logger.info("[WarningToIssueConverter] Created issue: #{issue.title}")
        {:ok, issue}

      {:error, changeset} ->
        Logger.warning(
          "[WarningToIssueConverter] Failed to create issue: #{inspect(changeset.errors)}"
        )

        {:error, changeset}
    end
  rescue
    e ->
      Logger.warning("[WarningToIssueConverter] Error creating issue: #{inspect(e)}")
      {:error, e}
  end

  defp build_issue_title(warning) do
    category = Map.get(warning, :category, :general)
    message = Map.get(warning, :message, "Unknown warning")

    # Truncate message for title
    truncated_message =
      message
      |> String.slice(0, 80)
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    "[#{category}] #{truncated_message}"
  end

  defp build_issue_description(warning) do
    """
    ## Runtime Warning Details

    **Category**: #{Map.get(warning, :category, :general)}
    **Occurrences**: #{Map.get(warning, :count, 1)}
    **First Seen**: #{format_datetime(Map.get(warning, :first_seen_at))}
    **Last Seen**: #{format_datetime(Map.get(warning, :last_seen_at))}

    ### Message

    ```
    #{Map.get(warning, :message, "No message")}
    ```

    ### Source Location

    - **File**: #{Map.get(warning, :source_file, "Unknown")}
    - **Line**: #{Map.get(warning, :source_line, "Unknown")}
    - **Function**: #{Map.get(warning, :source_function, "Unknown")}
    - **Module**: #{Map.get(warning, :module, "Unknown")}

    ### Metadata

    ```json
    #{Jason.encode!(Map.get(warning, :metadata, %{}), pretty: true)}
    ```

    ### Suggested Fix

    #{get_fix_suggestion(warning)}

    ---

    _Auto-generated by Runtime Warning Monitor_
    """
  end

  defp build_labels(warning) do
    category = Map.get(warning, :category, :general)
    auto_fixable = is_auto_fixable?(warning)

    base_labels = [:auto_generated, :runtime_warning, category]

    if auto_fixable do
      base_labels ++ [:auto_fixable]
    else
      base_labels
    end
  end

  defp category_to_priority(category) do
    case category do
      c when c in @immediate_categories -> :urgent
      c when c in @high_priority_categories -> :high
      :compile -> :normal
      :general -> :low
      _ -> :normal
    end
  end

  defp is_auto_fixable?(warning) do
    category = Map.get(warning, :category, :general)
    message = Map.get(warning, :message, "")

    # Categories that are typically auto-fixable
    auto_fixable_categories = [:compile, :credo, :deprecation]

    category in auto_fixable_categories or
      # Specific patterns we can fix
      String.contains?(message, "unused variable") or
      String.contains?(message, "missing @impl") or
      String.contains?(message, "Logger.warn is deprecated") or
      String.contains?(message, "String.to_atom")
  end

  defp get_fix_suggestion(warning) do
    message = Map.get(warning, :message, "")

    cond do
      String.contains?(message, "unused variable") ->
        """
        **Auto-fixable**: Yes

        Prefix the variable with underscore to indicate it's intentionally unused:
        ```elixir
        _unused_variable = value
        ```
        """

      String.contains?(message, "missing @impl") ->
        """
        **Auto-fixable**: Yes

        Add `@impl true` annotation above the callback function:
        ```elixir
        @impl true
        def callback_function(args) do
          # ...
        end
        ```
        """

      String.contains?(message, "Logger.warn is deprecated") ->
        """
        **Auto-fixable**: Yes

        Replace `Logger.warn` with `Logger.warning`:
        ```elixir
        Logger.warning("message")
        ```
        """

      String.contains?(message, "String.to_atom") ->
        """
        **Auto-fixable**: Yes (with verification)

        Replace with `String.to_existing_atom` or use atoms directly:
        ```elixir
        String.to_existing_atom(string)
        ```

        ⚠️ Ensure the atom exists before conversion.
        """

      String.contains?(message, "Process.sleep") ->
        """
        **Auto-fixable**: Yes

        Replace with non-blocking alternatives:
        ```elixir
        Process.send_after(self(), :continue, delay_ms)
        ```
        """

      true ->
        """
        **Auto-fixable**: No

        This warning requires manual review and fix.
        """
    end
  end

  defp warning_age_hours(warning) do
    first_seen = Map.get(warning, :first_seen_at)

    if first_seen do
      now = DateTime.utc_now()
      DateTime.diff(now, first_seen, :hour)
    else
      0
    end
  end

  defp format_datetime(nil), do: "Unknown"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
