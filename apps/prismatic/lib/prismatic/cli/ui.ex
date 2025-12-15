defmodule Prismatic.CLI.UI do
  @moduledoc """
  Enhanced CLI UI utilities for Prismatic Platform commands.

  Provides consistent branding, panels, progress bars, status indicators,
  and formatting utilities for all CLI mix tasks.

  Uses `Prismatic.CLI.Theme` for centralized styling configuration.

  ## Features

    * ASCII art branding headers
    * Box-drawing panel components
    * Progress bars with percentage
    * Status bars with system info
    * Color-coded output
    * Consistent typography

  ## Usage

      alias Prismatic.CLI.UI

      # Print branded header
      UI.header("DARWINIAN EVOLUTION", :darwin)

      # Print info panel
      UI.panel("Configuration", [
        {"Task Type", "email_investigation"},
        {"Generations", 50},
        {"Population", 30}
      ])

      # Print progress bar
      UI.progress_bar(75, 100, "Evolution Progress")

      # Print status
      UI.status(:healthy, "GeneticIREngine")
  """

  alias Prismatic.CLI.Theme

  # Delegate to Theme module for colors and box characters
  defp color(key), do: Theme.color(key)
  defp box(key), do: Theme.box(key)
  defp logo(key), do: Theme.logo(key)

  # ============================================================================
  # Public API - Headers
  # ============================================================================

  @doc """
  Prints a branded header with ASCII art logo.

  ## Options

    * `:darwin` - Darwin evolution logo
    * `:mendel` - Mendel genetics logo
    * `:mycelium` - Mycelium network logo
    * `:evolve` - Evolve quality logo
    * `:prismatic` - Generic Prismatic logo

  ## Example

      UI.header("DARWINIAN EVOLUTION", :darwin)
  """
  @spec header(String.t(), atom()) :: :ok
  def header(title, logo_type \\ :prismatic) do
    IO.puts("")
    IO.puts(color(:primary) <> logo(logo_type) <> color(:reset))
    IO.puts("")
    IO.puts(color(:header) <> center_text("[ #{title} ]", 76) <> color(:reset))
    IO.puts("")
    :ok
  end

  @doc """
  Prints a simple section header without logo.

  ## Example

      UI.section_header("EVOLUTION RESULTS")
  """
  @spec section_header(String.t()) :: :ok
  def section_header(title) do
    width = 76
    line = String.duplicate(box(:d_horizontal), width)

    IO.puts("")
    IO.puts(color(:border) <> box(:d_top_left) <> line <> box(:d_top_right) <> color(:reset))

    IO.puts(
      color(:border) <>
        box(:d_vertical) <>
        color(:reset) <>
        color(:header) <>
        center_text(title, width) <>
        color(:reset) <>
        color(:border) <> box(:d_vertical) <> color(:reset)
    )

    IO.puts(
      color(:border) <> box(:d_bottom_left) <> line <> box(:d_bottom_right) <> color(:reset)
    )

    :ok
  end

  # ============================================================================
  # Public API - Panels
  # ============================================================================

  @doc """
  Prints a bordered panel with title and key-value pairs.

  ## Example

      UI.panel("Configuration", [
        {"Task Type", "email_investigation"},
        {"Generations", 50},
        {"Population", 30}
      ])
  """
  @spec panel(String.t(), [{String.t() | atom(), any()}]) :: :ok
  def panel(title, items) when is_list(items) do
    width = 50
    content_width = width - 4

    # Calculate max label width for alignment
    max_label =
      items
      |> Enum.map(fn {label, _} -> String.length(to_string(label)) end)
      |> Enum.max(fn -> 0 end)

    # Top border with title
    title_str = " #{title} "
    title_len = String.length(title_str)
    left_pad = div(width - title_len, 2)
    right_pad = width - title_len - left_pad

    IO.puts("")

    IO.puts(
      color(:border) <>
        box(:top_left) <>
        String.duplicate(box(:horizontal), left_pad) <>
        color(:header) <>
        title_str <>
        color(:border) <>
        String.duplicate(box(:horizontal), right_pad) <>
        box(:top_right) <>
        color(:reset)
    )

    # Content rows
    Enum.each(items, fn {label, value} ->
      label_str = String.pad_trailing(to_string(label) <> ":", max_label + 1)
      value_str = format_value(value)
      content = "  " <> label_str <> " " <> value_str

      IO.puts(
        color(:border) <>
          box(:vertical) <>
          color(:reset) <>
          color(:label) <>
          "  #{label_str}" <>
          color(:reset) <>
          color(:value) <>
          " #{value_str}" <>
          color(:reset) <>
          String.duplicate(" ", max(0, content_width - String.length(content))) <>
          color(:border) <> box(:vertical) <> color(:reset)
      )
    end)

    # Bottom border
    IO.puts(
      color(:border) <>
        box(:bottom_left) <>
        String.duplicate(box(:horizontal), width) <>
        box(:bottom_right) <>
        color(:reset)
    )

    :ok
  end

  @doc """
  Prints a simple info box with content.

  ## Example

      UI.info_box("Evolution complete", :success)
  """
  @spec info_box(String.t(), atom()) :: :ok
  def info_box(message, type \\ :info) do
    color =
      case type do
        :success -> color(:success)
        :warning -> color(:warning)
        :error -> color(:error)
        _ -> color(:info)
      end

    icon =
      case type do
        :success -> "[OK]"
        :warning -> "[!]"
        :error -> "[X]"
        _ -> "[i]"
      end

    width = String.length(message) + 8
    padding = String.duplicate(" ", 2)

    IO.puts("")

    IO.puts(
      color <>
        box(:top_left) <>
        String.duplicate(box(:horizontal), width) <> box(:top_right) <> color(:reset)
    )

    IO.puts(
      color <>
        box(:vertical) <>
        padding <> icon <> " " <> message <> padding <> box(:vertical) <> color(:reset)
    )

    IO.puts(
      color <>
        box(:bottom_left) <>
        String.duplicate(box(:horizontal), width) <> box(:bottom_right) <> color(:reset)
    )

    :ok
  end

  # ============================================================================
  # Public API - Progress & Status
  # ============================================================================

  @doc """
  Prints a progress bar with percentage.

  ## Example

      UI.progress_bar(75, 100, "Evolution Progress")
  """
  @spec progress_bar(number(), number(), String.t()) :: :ok
  def progress_bar(current, total, label \\ "") do
    percentage = if total > 0, do: round(current / total * 100), else: 0
    bar_width = 40
    filled = round(percentage / 100 * bar_width)
    empty = bar_width - filled

    bar =
      String.duplicate(box(:progress_full), filled) <>
        String.duplicate(box(:progress_empty), empty)

    color =
      cond do
        percentage >= 90 -> color(:success)
        percentage >= 50 -> color(:accent)
        true -> color(:primary)
      end

    label_str = if label != "", do: " #{label}: ", else: " "

    IO.puts(
      color(:label) <>
        label_str <>
        color(:reset) <>
        color(:dim) <>
        "[" <>
        color(:reset) <>
        color <>
        bar <>
        color(:reset) <>
        color(:dim) <>
        "]" <>
        color(:reset) <>
        color <> " #{percentage}%" <> color(:reset)
    )

    :ok
  end

  @doc """
  Prints a mini progress indicator for inline use.

  ## Example

      UI.mini_progress(0.75)
  """
  @spec mini_progress(float()) :: String.t()
  def mini_progress(value) when is_float(value) do
    percentage = round(value * 100)
    bar_width = 10
    filled = round(value * bar_width)
    empty = bar_width - filled

    bar =
      String.duplicate(box(:progress_full), filled) <>
        String.duplicate(box(:progress_empty), empty)

    "[#{bar}] #{percentage}%"
  end

  def mini_progress(_), do: "[----------] 0%"

  @doc """
  Prints component status with icon.

  ## Example

      UI.status(:healthy, "GeneticIREngine")
      UI.status(:degraded, "NeuralMutation")
      UI.status(:offline, "Island.Evolution")
  """
  @spec status(atom(), String.t()) :: :ok
  def status(state, name) do
    {icon, color, label} =
      case state do
        :healthy -> {"[OK]", color(:success), "HEALTHY"}
        :running -> {"[>>]", color(:success), "RUNNING"}
        :degraded -> {"[!]", color(:warning), "DEGRADED"}
        :warning -> {"[!]", color(:warning), "WARNING"}
        :offline -> {"[X]", color(:error), "OFFLINE"}
        :error -> {"[X]", color(:error), "ERROR"}
        :not_started -> {"[.]", color(:dim), "NOT STARTED"}
        _ -> {"[?]", color(:dim), "UNKNOWN"}
      end

    IO.puts(
      color(:label) <>
        "  #{String.pad_trailing(name <> ":", 25)}" <>
        color(:reset) <>
        color <> icon <> " " <> label <> color(:reset)
    )

    :ok
  end

  # ============================================================================
  # Public API - Tables
  # ============================================================================

  @doc """
  Prints a formatted table with headers and rows.

  ## Example

      UI.table(
        ["Island", "Best", "Avg", "Diversity"],
        [
          ["0", "0.94", "0.82", "0.65"],
          ["1", "0.91", "0.79", "0.72"],
          ["2", "0.88", "0.77", "0.68"]
        ]
      )
  """
  @spec table([String.t()], [[String.t()]]) :: :ok
  def table(headers, rows) do
    # Calculate column widths
    all_rows = [headers | rows]

    col_widths =
      for col <- 0..(length(headers) - 1) do
        all_rows
        |> Enum.map(fn row -> String.length(to_string(Enum.at(row, col, ""))) end)
        |> Enum.max()
        |> max(5)
      end

    total_width = Enum.sum(col_widths) + length(col_widths) * 3 + 1

    # Top border
    IO.puts(
      color(:border) <>
        box(:top_left) <>
        String.duplicate(box(:horizontal), total_width) <>
        box(:top_right) <> color(:reset)
    )

    # Header row
    header_str =
      headers
      |> Enum.with_index()
      |> Enum.map(fn {h, i} -> String.pad_trailing(to_string(h), Enum.at(col_widths, i)) end)
      |> Enum.join(" " <> color(:dim) <> "|" <> color(:reset) <> " ")

    IO.puts(
      color(:border) <>
        box(:vertical) <>
        color(:reset) <>
        " " <>
        color(:header) <>
        header_str <>
        color(:reset) <>
        " " <>
        color(:border) <> box(:vertical) <> color(:reset)
    )

    # Separator
    IO.puts(
      color(:border) <>
        box(:t_right) <>
        String.duplicate(box(:horizontal), total_width) <>
        box(:t_left) <> color(:reset)
    )

    # Data rows
    Enum.each(rows, fn row ->
      row_str =
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, i} ->
          String.pad_trailing(to_string(cell), Enum.at(col_widths, i))
        end)
        |> Enum.join(" " <> color(:dim) <> "|" <> color(:reset) <> " ")

      IO.puts(
        color(:border) <>
          box(:vertical) <>
          color(:reset) <>
          " " <>
          color(:value) <>
          row_str <>
          color(:reset) <>
          " " <>
          color(:border) <> box(:vertical) <> color(:reset)
      )
    end)

    # Bottom border
    IO.puts(
      color(:border) <>
        box(:bottom_left) <>
        String.duplicate(box(:horizontal), total_width) <>
        box(:bottom_right) <> color(:reset)
    )

    :ok
  end

  # ============================================================================
  # Public API - Status Bar
  # ============================================================================

  @doc """
  Prints a status bar with system information.

  ## Example

      UI.status_bar(%{
        platform: "Prismatic",
        version: "2.0.0",
        mode: "EVOLUTION",
        timestamp: DateTime.utc_now()
      })
  """
  @spec status_bar(map()) :: :ok
  def status_bar(info) do
    platform = Map.get(info, :platform, "Prismatic")
    version = Map.get(info, :version, "2.0")
    mode = Map.get(info, :mode, "ACTIVE")
    timestamp = Map.get(info, :timestamp, DateTime.utc_now())

    time_str = Calendar.strftime(timestamp, "%H:%M:%S")
    date_str = Calendar.strftime(timestamp, "%Y-%m-%d")

    width = 76

    left_content = " #{platform} v#{version} | #{mode}"
    right_content = "#{date_str} #{time_str} "
    padding = width - String.length(left_content) - String.length(right_content)

    IO.puts("")
    IO.puts(color(:dim) <> String.duplicate(box(:horizontal), 78) <> color(:reset))

    IO.puts(
      color(:primary) <>
        left_content <>
        color(:reset) <>
        String.duplicate(" ", max(0, padding)) <>
        color(:dim) <> right_content <> color(:reset)
    )

    IO.puts(color(:dim) <> String.duplicate(box(:horizontal), 78) <> color(:reset))
    :ok
  end

  # ============================================================================
  # Public API - Messages
  # ============================================================================

  @doc """
  Prints a labeled info line.
  """
  @spec info(String.t(), any()) :: :ok
  def info(label, value) do
    IO.puts(
      color(:label) <>
        "#{label}:" <>
        color(:reset) <>
        " " <>
        color(:value) <> format_value(value) <> color(:reset)
    )

    :ok
  end

  @doc """
  Prints a success message.
  """
  @spec success(String.t()) :: :ok
  def success(message) do
    IO.puts(color(:success) <> "[OK] " <> message <> color(:reset))
    :ok
  end

  @doc """
  Prints a warning message.
  """
  @spec warning(String.t()) :: :ok
  def warning(message) do
    IO.puts(color(:warning) <> "[!] " <> message <> color(:reset))
    :ok
  end

  @doc """
  Prints an error message.
  """
  @spec error(String.t()) :: :ok
  def error(message) do
    IO.puts(color(:error) <> "[X] " <> message <> color(:reset))
    :ok
  end

  @doc """
  Prints a dim/muted message.
  """
  @spec dim(String.t()) :: :ok
  def dim(message) do
    IO.puts(color(:dim) <> message <> color(:reset))
    :ok
  end

  @doc """
  Prints an empty line.
  """
  @spec newline() :: :ok
  def newline do
    IO.puts("")
    :ok
  end

  @doc """
  Prints a horizontal divider.
  """
  @spec divider() :: :ok
  def divider do
    IO.puts(color(:dim) <> String.duplicate(box(:horizontal), 60) <> color(:reset))
    :ok
  end

  # ============================================================================
  # Public API - Special Formatting
  # ============================================================================

  @doc """
  Formats a fitness value with color coding.
  """
  @spec format_fitness(float()) :: String.t()
  def format_fitness(value) when is_float(value) do
    color =
      cond do
        value >= 0.9 -> color(:success)
        value >= 0.7 -> color(:accent)
        value >= 0.5 -> color(:warning)
        true -> color(:error)
      end

    rounded = Float.round(value, 4) |> to_string()
    color <> rounded <> color(:reset)
  end

  def format_fitness(value), do: to_string(value)

  @doc """
  Formats a percentage change with + or - and color.
  """
  @spec format_change(float()) :: String.t()
  def format_change(value) when is_float(value) do
    sign = if value >= 0, do: "+", else: ""
    color = if value >= 0, do: color(:success), else: color(:error)
    rounded = Float.round(value, 1) |> to_string()
    color <> sign <> rounded <> "%" <> color(:reset)
  end

  def format_change(value), do: to_string(value)

  @doc """
  Formats a duration in milliseconds to human readable.
  """
  @spec format_duration(integer()) :: String.t()
  def format_duration(ms) when is_integer(ms) do
    cond do
      ms < 1000 -> "#{ms}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      true -> "#{Float.round(ms / 60_000, 1)}min"
    end
  end

  def format_duration(ms), do: "#{ms}ms"

  @doc """
  Formats a state atom to a colored string indicator.

  ## Example

      UI.format_state(:healthy)    # => "[OK]"
      UI.format_state(:degraded)   # => "[!]"
      UI.format_state(:error)      # => "[X]"
  """
  @spec format_state(atom()) :: String.t()
  def format_state(state) do
    {icon, color} =
      case state do
        :healthy -> {"[OK]", color(:success)}
        :running -> {"[>>]", color(:success)}
        :degraded -> {"[!]", color(:warning)}
        :warning -> {"[!]", color(:warning)}
        :offline -> {"[X]", color(:error)}
        :error -> {"[X]", color(:error)}
        :not_started -> {"[.]", color(:dim)}
        _ -> {"[?]", color(:dim)}
      end

    color <> icon <> color(:reset)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp center_text(text, width) do
    text_len = String.length(text)

    if text_len >= width do
      text
    else
      left_pad = div(width - text_len, 2)
      right_pad = width - text_len - left_pad
      String.duplicate(" ", left_pad) <> text <> String.duplicate(" ", right_pad)
    end
  end

  defp format_value(value) when is_float(value), do: Float.round(value, 4) |> to_string()
  defp format_value(value) when is_integer(value), do: to_string(value)
  defp format_value(value) when is_atom(value), do: to_string(value)
  defp format_value(value) when is_binary(value), do: value
  defp format_value(value), do: inspect(value)
end
