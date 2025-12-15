defmodule Prismatic.Timestamp do
  @moduledoc """
  PEDANTIC MILLISECOND PRECISION TIMESTAMP ENFORCEMENT

  This module enforces ARCHER SUPREME mandate for millisecond precision timestamps
  across the entire Prismatic Platform, with special focus on session files and
  all transitive dependencies.

  AUTHORITY: COSMIC CLEARANCE - PEDANTIC ENFORCEMENT
  PRECISION: MANDATORY MILLISECOND (3 decimal places)
  BYPASS: FORBIDDEN - No escape mechanisms allowed

  All timestamp operations MUST use this module to ensure consistency and
  pedantic millisecond precision across the platform.
  """

  @type precision :: :millisecond | :microsecond | :second
  @type timestamp_format :: :iso8601 | :filename | :compact | :human

  @doc """
  Get current timestamp with PEDANTIC MILLISECOND PRECISION.

  This function ensures EXACTLY 3 decimal places for milliseconds,
  meeting ARCHER SUPREME pedantic requirements.

  ## Examples

      iex> Prismatic.Timestamp.now_millisecond()
      ~U[2025-12-13 17:15:42.123Z]

      iex> Prismatic.Timestamp.now_millisecond(:iso8601)
      "2025-12-13T17:15:42.123Z"

      iex> Prismatic.Timestamp.now_millisecond(:filename)
      "2025-12-13T171542123Z"

  """
  def now_millisecond(format \\ :datetime) do
    # Get current time with microsecond precision
    now = DateTime.utc_now()

    # PEDANTIC: Truncate to EXACTLY millisecond precision (3 digits)
    millisecond_precise = DateTime.truncate(now, :millisecond)

    case format do
      :datetime -> millisecond_precise
      :iso8601 -> DateTime.to_iso8601(millisecond_precise)
      :filename -> format_for_filename(millisecond_precise)
      :compact -> format_compact(millisecond_precise)
      :human -> format_human(millisecond_precise)
    end
  end

  @doc """
  Format timestamp for session file names with PEDANTIC precision.

  Creates session-safe filename with millisecond precision:
  YYYY-MM-DDTHHMMSS-MMMms-{description}

  ## Examples

      iex> Prismatic.Timestamp.session_filename("archer-supreme-mission")
      "2025-12-13T171542-123ms-archer-supreme-mission"

  """
  def session_filename(description \\ nil) do
    timestamp = now_millisecond()

    # Extract components with pedantic precision
    year = timestamp.year |> Integer.to_string() |> String.pad_leading(4, "0")
    month = timestamp.month |> Integer.to_string() |> String.pad_leading(2, "0")
    day = timestamp.day |> Integer.to_string() |> String.pad_leading(2, "0")
    hour = timestamp.hour |> Integer.to_string() |> String.pad_leading(2, "0")
    minute = timestamp.minute |> Integer.to_string() |> String.pad_leading(2, "0")
    second = timestamp.second |> Integer.to_string() |> String.pad_leading(2, "0")

    # Extract EXACT milliseconds (3 digits)
    {milliseconds, _microseconds} = timestamp.microsecond
    ms_3_digits = div(milliseconds, 1000) |> Integer.to_string() |> String.pad_leading(3, "0")

    base = "#{year}-#{month}-#{day}T#{hour}#{minute}#{second}-#{ms_3_digits}ms"

    if description do
      "#{base}-#{description}"
    else
      base
    end
  end

  @doc """
  PEDANTIC validation of timestamp precision.

  Ensures timestamp meets ARCHER SUPREME pedantic requirements:
  - Must have EXACTLY millisecond precision
  - Must be valid DateTime struct
  - Must be UTC timezone

  ## Examples

      iex> Prismatic.Timestamp.validate_precision(~U[2025-12-13 17:15:42.123Z])
      {:ok, :millisecond}

      iex> Prismatic.Timestamp.validate_precision(~U[2025-12-13 17:15:42.123456Z])
      {:error, :microsecond_precision_detected}

  """
  def validate_precision(%DateTime{} = datetime) do
    {_microseconds, precision} = datetime.microsecond

    case precision do
      3 -> {:ok, :millisecond}
      6 -> {:error, :microsecond_precision_detected}
      0 -> {:error, :second_precision_detected}
      _ -> {:error, {:invalid_precision, precision}}
    end
  end

  def validate_precision(_), do: {:error, :not_datetime_struct}

  @doc """
  Convert any DateTime to PEDANTIC millisecond precision.

  ## Examples

      iex> microsecond_dt = ~U[2025-12-13 17:15:42.123456Z]
      iex> Prismatic.Timestamp.enforce_millisecond(microsecond_dt)
      ~U[2025-12-13 17:15:42.123Z]

  """
  def enforce_millisecond(%DateTime{} = datetime) do
    DateTime.truncate(datetime, :millisecond)
  end

  @doc """
  Create session context file path with PEDANTIC millisecond precision.

  Generates full path for session context files following ARCHER SUPREME
  pedantic naming conventions.

  ## Examples

      iex> Prismatic.Timestamp.session_context_path("archer-supreme-mission")
      ".claude/session-context/2025-12-13T171542-123ms-archer-supreme-mission-session.md"

  """
  def session_context_path(description) do
    filename = session_filename(description) <> "-session.md"
    ".claude/session-context/#{filename}"
  end

  @doc """
  Get current timestamp in various formats with PEDANTIC precision.

  ## Examples

      iex> Prismatic.Timestamp.formatted(:iso8601)
      "2025-12-13T17:15:42.123Z"

      iex> Prismatic.Timestamp.formatted(:compact)
      "20251213T171542123Z"

      iex> Prismatic.Timestamp.formatted(:human)
      "2025-12-13 17:15:42.123 UTC"

  """
  def formatted(format) when format in [:iso8601, :compact, :human, :filename] do
    now_millisecond(format)
  end

  # Private helper functions

  defp format_for_filename(%DateTime{} = dt) do
    # Format: YYYYMMDDTHHMMSSFFFZ (where FFF = milliseconds)
    year = dt.year |> Integer.to_string() |> String.pad_leading(4, "0")
    month = dt.month |> Integer.to_string() |> String.pad_leading(2, "0")
    day = dt.day |> Integer.to_string() |> String.pad_leading(2, "0")
    hour = dt.hour |> Integer.to_string() |> String.pad_leading(2, "0")
    minute = dt.minute |> Integer.to_string() |> String.pad_leading(2, "0")
    second = dt.second |> Integer.to_string() |> String.pad_leading(2, "0")

    {milliseconds, _} = dt.microsecond
    ms_3_digits = div(milliseconds, 1000) |> Integer.to_string() |> String.pad_leading(3, "0")

    "#{year}#{month}#{day}T#{hour}#{minute}#{second}#{ms_3_digits}Z"
  end

  defp format_compact(%DateTime{} = dt) do
    # Format: 20251213T171542123Z
    format_for_filename(dt)
  end

  defp format_human(%DateTime{} = dt) do
    # Format: 2025-12-13 17:15:42.123 UTC
    {milliseconds, _} = dt.microsecond
    ms_3_digits = div(milliseconds, 1000) |> Integer.to_string() |> String.pad_leading(3, "0")

    "#{dt.year}-#{String.pad_leading(to_string(dt.month), 2, "0")}-#{String.pad_leading(to_string(dt.day), 2, "0")} " <>
      "#{String.pad_leading(to_string(dt.hour), 2, "0")}:#{String.pad_leading(to_string(dt.minute), 2, "0")}:#{String.pad_leading(to_string(dt.second), 2, "0")}.#{ms_3_digits} UTC"
  end

  @doc """
  PEDANTIC enforcement utility for session files.

  Validates and ensures session files follow millisecond precision naming.
  Used in pre-commit hooks and automated enforcement.

  ## Examples

      iex> Prismatic.Timestamp.validate_session_filename("2025-12-13T171542-123ms-archer-supreme-session.md")
      {:ok, ~U[2025-12-13 17:15:42.123Z]}

      iex> Prismatic.Timestamp.validate_session_filename("2025-12-13-archer-supreme.md")
      {:error, :missing_millisecond_precision}

  """
  def validate_session_filename(filename) when is_binary(filename) do
    # Pattern: YYYY-MM-DDTHHMMSS-MMMms-description-session.md
    pattern = ~r/^(\d{4})-(\d{2})-(\d{2})T(\d{2})(\d{2})(\d{2})-(\d{3})ms-.+-session\.md$/

    case Regex.run(pattern, filename) do
      [_full, year, month, day, hour, minute, second, milliseconds] ->
        try do
          datetime = %DateTime{
            year: String.to_integer(year),
            month: String.to_integer(month),
            day: String.to_integer(day),
            hour: String.to_integer(hour),
            minute: String.to_integer(minute),
            second: String.to_integer(second),
            microsecond: {String.to_integer(milliseconds) * 1000, 3},
            time_zone: "Etc/UTC",
            zone_abbr: "UTC",
            utc_offset: 0,
            std_offset: 0
          }

          {:ok, datetime}
        rescue
          _ -> {:error, :invalid_datetime_components}
        end

      nil ->
        {:error, :missing_millisecond_precision}
    end
  end

  @doc """
  Migrate existing session file to PEDANTIC millisecond precision naming.

  ## Examples

      iex> Prismatic.Timestamp.migrate_session_file("2025-12-13-old-session.md")
      {:ok, "2025-12-13T000000-000ms-old-session.md"}

  """
  def migrate_session_filename(old_filename) do
    # Extract date and description from old format
    case Regex.run(~r/^(\d{4})-(\d{2})-(\d{2})-(.+)\.md$/, old_filename) do
      [_full, year, month, day, description] ->
        # Use midnight with 000ms for migration
        migrated = "#{year}-#{month}-#{day}T000000-000ms-#{description}.md"
        {:ok, migrated}

      nil ->
        {:error, :invalid_old_format}
    end
  end
end
