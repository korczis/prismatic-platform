defmodule PrismaticCore.TestLogFormatter do
  @moduledoc """
  Custom log formatter for tests that includes all metadata in output.
  This ensures metadata keys can be tested in capture_log assertions.
  """

  def format(level, message, timestamp, metadata) do
    # Format metadata as key=value pairs
    metadata_str =
      metadata
      |> Keyword.delete(:time)
      |> Keyword.delete(:file)
      |> Keyword.delete(:line)
      |> Keyword.delete(:pid)
      |> Keyword.delete(:gl)
      |> Keyword.delete(:mfa)
      |> Keyword.delete(:domain)
      |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
      |> Enum.join(" ")

    # Build log line with metadata
    time_str = format_time(timestamp)
    metadata_part = if metadata_str != "", do: " " <> metadata_str, else: ""

    "#{time_str}#{metadata_part} [#{level}] #{message}\n"
  rescue
    _ -> "#{level}: #{message}\n"
  end

  defp format_time({{_y, _m, _d}, {h, min, s, ms}}) do
    "#{pad(h)}:#{pad(min)}:#{pad(s)}.#{pad(div(ms, 1000), 3)}"
  end

  defp pad(int, count \\ 2) do
    int
    |> Integer.to_string()
    |> String.pad_leading(count, "0")
  end
end
