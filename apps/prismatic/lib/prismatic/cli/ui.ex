defmodule Prismatic.CLI.UI do
  @moduledoc """
  Enhanced CLI UI utilities for Prismatic Platform commands.

  Provides consistent branding, panels, progress bars, status indicators,
  and formatting utilities for all CLI mix tasks.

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

  # ============================================================================
  # ANSI Color Palette
  # ============================================================================

  @colors %{
    # Primary colors
    primary: IO.ANSI.cyan(),
    secondary: IO.ANSI.magenta(),
    accent: IO.ANSI.yellow(),

    # Status colors
    success: IO.ANSI.green(),
    warning: IO.ANSI.yellow(),
    error: IO.ANSI.red(),
    info: IO.ANSI.blue(),

    # UI elements
    border: IO.ANSI.cyan(),
    header: IO.ANSI.magenta(),
    label: IO.ANSI.blue(),
    value: IO.ANSI.white(),
    dim: IO.ANSI.light_black(),

    # Reset
    reset: IO.ANSI.reset()
  }

  # ============================================================================
  # Box Drawing Characters
  # ============================================================================

  @box %{
    # Single line box
    top_left: "┌",
    top_right: "┐",
    bottom_left: "└",
    bottom_right: "┘",
    horizontal: "─",
    vertical: "│",
    t_down: "┬",
    t_up: "┴",
    t_right: "├",
    t_left: "┤",
    cross: "┼",

    # Double line box
    d_top_left: "╔",
    d_top_right: "╗",
    d_bottom_left: "╚",
    d_bottom_right: "╝",
    d_horizontal: "═",
    d_vertical: "║",

    # Progress bar
    progress_full: "█",
    progress_partial: "▓",
    progress_empty: "░"
  }

  # ============================================================================
  # ASCII Art Logos
  # ============================================================================

  @darwin_logo """
  ╔══════════════════════════════════════════════════════════════════════════╗
  ║  ██████╗  █████╗ ██████╗ ██╗    ██╗██╗███╗   ██╗██╗███████╗███████╗    ║
  ║  ██╔══██╗██╔══██╗██╔══██╗██║    ██║██║████╗  ██║██║╚══███╔╝██╔════╝    ║
  ║  ██║  ██║███████║██████╔╝██║ █╗ ██║██║██╔██╗ ██║██║  ███╔╝ █████╗      ║
  ║  ██║  ██║██╔══██║██╔══██╗██║███╗██║██║██║╚██╗██║██║ ███╔╝  ██╔══╝      ║
  ║  ██████╔╝██║  ██║██║  ██║╚███╔███╔╝██║██║ ╚████║██║███████╗███████╗    ║
  ║  ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝ ╚══╝╚══╝ ╚═╝╚═╝  ╚═══╝╚═╝╚══════╝╚══════╝    ║
  ╠══════════════════════════════════════════════════════════════════════════╣
  ║  PRISMATIC PLATFORM • Natural Selection Engine • IR/PVM Optimization     ║
  ╚══════════════════════════════════════════════════════════════════════════╝
  """

  @mendel_logo """
  ╔══════════════════════════════════════════════════════════════════════════╗
  ║  ███╗   ███╗███████╗███╗   ██╗██████╗ ███████╗██╗     ██╗███████╗███████╗║
  ║  ████╗ ████║██╔════╝████╗  ██║██╔══██╗██╔════╝██║     ██║╚══███╔╝██╔════╝║
  ║  ██╔████╔██║█████╗  ██╔██╗ ██║██║  ██║█████╗  ██║     ██║  ███╔╝ █████╗  ║
  ║  ██║╚██╔╝██║██╔══╝  ██║╚██╗██║██║  ██║██╔══╝  ██║     ██║ ███╔╝  ██╔══╝  ║
  ║  ██║ ╚═╝ ██║███████╗██║ ╚████║██████╔╝███████╗███████╗██║███████╗███████╗║
  ║  ╚═╝     ╚═╝╚══════╝╚═╝  ╚═══╝╚═════╝ ╚══════╝╚══════╝╚═╝╚══════╝╚══════╝║
  ╠══════════════════════════════════════════════════════════════════════════╣
  ║  PRISMATIC PLATFORM • Genetic Algorithm Engine • Evolutionary Computing  ║
  ╚══════════════════════════════════════════════════════════════════════════╝
  """

  @prismatic_logo """
  ╔══════════════════════════════════════════════════════════════════════════╗
  ║  ██████╗ ██████╗ ██╗███████╗███╗   ███╗ █████╗ ████████╗██╗ ██████╗     ║
  ║  ██╔══██╗██╔══██╗██║██╔════╝████╗ ████║██╔══██╗╚══██╔══╝██║██╔════╝     ║
  ║  ██████╔╝██████╔╝██║███████╗██╔████╔██║███████║   ██║   ██║██║          ║
  ║  ██╔═══╝ ██╔══██╗██║╚════██║██║╚██╔╝██║██╔══██║   ██║   ██║██║          ║
  ║  ██║     ██║  ██║██║███████║██║ ╚═╝ ██║██║  ██║   ██║   ██║╚██████╗     ║
  ║  ╚═╝     ╚═╝  ╚═╝╚═╝╚══════╝╚═╝     ╚═╝╚═╝  ╚═╝   ╚═╝   ╚═╝ ╚═════╝     ║
  ╠══════════════════════════════════════════════════════════════════════════╣
  ║  INTELLIGENCE PLATFORM • Multi-Domain OSINT • Advanced Analytics         ║
  ╚══════════════════════════════════════════════════════════════════════════╝
  """

  @mycelium_logo """
  ╔══════════════════════════════════════════════════════════════════════════╗
  ║  ███╗   ███╗██╗   ██╗ ██████╗███████╗██╗     ██╗██╗   ██╗███╗   ███╗    ║
  ║  ████╗ ████║╚██╗ ██╔╝██╔════╝██╔════╝██║     ██║██║   ██║████╗ ████║    ║
  ║  ██╔████╔██║ ╚████╔╝ ██║     █████╗  ██║     ██║██║   ██║██╔████╔██║    ║
  ║  ██║╚██╔╝██║  ╚██╔╝  ██║     ██╔══╝  ██║     ██║██║   ██║██║╚██╔╝██║    ║
  ║  ██║ ╚═╝ ██║   ██║   ╚██████╗███████╗███████╗██║╚██████╔╝██║ ╚═╝ ██║    ║
  ║  ╚═╝     ╚═╝   ╚═╝    ╚═════╝╚══════╝╚══════╝╚═╝ ╚═════╝ ╚═╝     ╚═╝    ║
  ╠══════════════════════════════════════════════════════════════════════════╣
  ║  PRISMATIC PLATFORM • Mycelial Network • Pattern Propagation Engine      ║
  ╚══════════════════════════════════════════════════════════════════════════╝
  """

  @evolve_logo """
  ╔══════════════════════════════════════════════════════════════════════════╗
  ║  ███████╗██╗   ██╗ ██████╗ ██╗    ██╗   ██╗███████╗                      ║
  ║  ██╔════╝██║   ██║██╔═══██╗██║    ██║   ██║██╔════╝                      ║
  ║  █████╗  ██║   ██║██║   ██║██║    ██║   ██║█████╗                        ║
  ║  ██╔══╝  ╚██╗ ██╔╝██║   ██║██║    ╚██╗ ██╔╝██╔══╝                        ║
  ║  ███████╗ ╚████╔╝ ╚██████╔╝███████╗╚████╔╝ ███████╗                      ║
  ║  ╚══════╝  ╚═══╝   ╚═════╝ ╚══════╝ ╚═══╝  ╚══════╝                      ║
  ╠══════════════════════════════════════════════════════════════════════════╣
  ║  PRISMATIC PLATFORM • Six Sigma Quality • Living AIAD Ecosystem          ║
  ╚══════════════════════════════════════════════════════════════════════════╝
  """

  # ============================================================================
  # Public API - Headers
  # ============================================================================

  @doc """
  Prints a branded header with ASCII art logo.

  ## Options

    * `:darwin` - Darwin evolution logo
    * `:mendel` - Mendel genetics logo
    * `:prismatic` - Generic Prismatic logo

  ## Example

      UI.header("DARWINIAN EVOLUTION", :darwin)
  """
  @spec header(String.t(), atom()) :: :ok
  def header(title, logo_type \\ :prismatic) do
    logo = case logo_type do
      :darwin -> @darwin_logo
      :mendel -> @mendel_logo
      :mycelium -> @mycelium_logo
      :evolve -> @evolve_logo
      _ -> @prismatic_logo
    end

    IO.puts("")
    IO.puts(@colors.primary <> logo <> @colors.reset)
    IO.puts("")
    IO.puts(@colors.header <> center_text("[ #{title} ]", 76) <> @colors.reset)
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
    line = String.duplicate(@box.d_horizontal, width)

    IO.puts("")
    IO.puts(@colors.border <> @box.d_top_left <> line <> @box.d_top_right <> @colors.reset)
    IO.puts(@colors.border <> @box.d_vertical <> @colors.reset <>
            @colors.header <> center_text(title, width) <> @colors.reset <>
            @colors.border <> @box.d_vertical <> @colors.reset)
    IO.puts(@colors.border <> @box.d_bottom_left <> line <> @box.d_bottom_right <> @colors.reset)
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
    max_label = items
    |> Enum.map(fn {label, _} -> String.length(to_string(label)) end)
    |> Enum.max(fn -> 0 end)

    # Top border with title
    title_str = " #{title} "
    title_len = String.length(title_str)
    left_pad = div(width - title_len, 2)
    right_pad = width - title_len - left_pad

    IO.puts("")
    IO.puts(@colors.border <>
            @box.top_left <>
            String.duplicate(@box.horizontal, left_pad) <>
            @colors.header <> title_str <> @colors.border <>
            String.duplicate(@box.horizontal, right_pad) <>
            @box.top_right <>
            @colors.reset)

    # Content rows
    Enum.each(items, fn {label, value} ->
      label_str = String.pad_trailing(to_string(label) <> ":", max_label + 1)
      value_str = format_value(value)
      content = "  " <> label_str <> " " <> value_str

      IO.puts(@colors.border <> @box.vertical <> @colors.reset <>
              @colors.label <> "  #{label_str}" <> @colors.reset <>
              @colors.value <> " #{value_str}" <> @colors.reset <>
              String.duplicate(" ", max(0, content_width - String.length(content))) <>
              @colors.border <> @box.vertical <> @colors.reset)
    end)

    # Bottom border
    IO.puts(@colors.border <>
            @box.bottom_left <>
            String.duplicate(@box.horizontal, width) <>
            @box.bottom_right <>
            @colors.reset)
    :ok
  end

  @doc """
  Prints a simple info box with content.

  ## Example

      UI.info_box("Evolution complete", :success)
  """
  @spec info_box(String.t(), atom()) :: :ok
  def info_box(message, type \\ :info) do
    color = case type do
      :success -> @colors.success
      :warning -> @colors.warning
      :error -> @colors.error
      _ -> @colors.info
    end

    icon = case type do
      :success -> "[OK]"
      :warning -> "[!]"
      :error -> "[X]"
      _ -> "[i]"
    end

    width = String.length(message) + 8
    padding = String.duplicate(" ", 2)

    IO.puts("")
    IO.puts(color <> @box.top_left <> String.duplicate(@box.horizontal, width) <> @box.top_right <> @colors.reset)
    IO.puts(color <> @box.vertical <> padding <> icon <> " " <> message <> padding <> @box.vertical <> @colors.reset)
    IO.puts(color <> @box.bottom_left <> String.duplicate(@box.horizontal, width) <> @box.bottom_right <> @colors.reset)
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

    bar = String.duplicate(@box.progress_full, filled) <>
          String.duplicate(@box.progress_empty, empty)

    color = cond do
      percentage >= 90 -> @colors.success
      percentage >= 50 -> @colors.accent
      true -> @colors.primary
    end

    label_str = if label != "", do: " #{label}: ", else: " "

    IO.puts(
      @colors.label <> label_str <> @colors.reset <>
      @colors.dim <> "[" <> @colors.reset <>
      color <> bar <> @colors.reset <>
      @colors.dim <> "]" <> @colors.reset <>
      color <> " #{percentage}%" <> @colors.reset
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

    bar = String.duplicate(@box.progress_full, filled) <>
          String.duplicate(@box.progress_empty, empty)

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
    {icon, color, label} = case state do
      :healthy -> {"[OK]", @colors.success, "HEALTHY"}
      :running -> {"[>>]", @colors.success, "RUNNING"}
      :degraded -> {"[!]", @colors.warning, "DEGRADED"}
      :warning -> {"[!]", @colors.warning, "WARNING"}
      :offline -> {"[X]", @colors.error, "OFFLINE"}
      :error -> {"[X]", @colors.error, "ERROR"}
      :not_started -> {"[.]", @colors.dim, "NOT STARTED"}
      _ -> {"[?]", @colors.dim, "UNKNOWN"}
    end

    IO.puts(
      @colors.label <> "  #{String.pad_trailing(name <> ":", 25)}" <> @colors.reset <>
      color <> icon <> " " <> label <> @colors.reset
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
    col_widths = for col <- 0..(length(headers) - 1) do
      all_rows
      |> Enum.map(fn row -> String.length(to_string(Enum.at(row, col, ""))) end)
      |> Enum.max()
      |> max(5)
    end

    total_width = Enum.sum(col_widths) + (length(col_widths) * 3) + 1

    # Top border
    IO.puts(@colors.border <> @box.top_left <>
            String.duplicate(@box.horizontal, total_width) <>
            @box.top_right <> @colors.reset)

    # Header row
    header_str = headers
    |> Enum.with_index()
    |> Enum.map(fn {h, i} -> String.pad_trailing(to_string(h), Enum.at(col_widths, i)) end)
    |> Enum.join(" " <> @colors.dim <> "|" <> @colors.reset <> " ")

    IO.puts(@colors.border <> @box.vertical <> @colors.reset <>
            " " <> @colors.header <> header_str <> @colors.reset <> " " <>
            @colors.border <> @box.vertical <> @colors.reset)

    # Separator
    IO.puts(@colors.border <> @box.t_right <>
            String.duplicate(@box.horizontal, total_width) <>
            @box.t_left <> @colors.reset)

    # Data rows
    Enum.each(rows, fn row ->
      row_str = row
      |> Enum.with_index()
      |> Enum.map(fn {cell, i} -> String.pad_trailing(to_string(cell), Enum.at(col_widths, i)) end)
      |> Enum.join(" " <> @colors.dim <> "|" <> @colors.reset <> " ")

      IO.puts(@colors.border <> @box.vertical <> @colors.reset <>
              " " <> @colors.value <> row_str <> @colors.reset <> " " <>
              @colors.border <> @box.vertical <> @colors.reset)
    end)

    # Bottom border
    IO.puts(@colors.border <> @box.bottom_left <>
            String.duplicate(@box.horizontal, total_width) <>
            @box.bottom_right <> @colors.reset)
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
    IO.puts(@colors.dim <> String.duplicate(@box.horizontal, 78) <> @colors.reset)
    IO.puts(
      @colors.primary <> left_content <> @colors.reset <>
      String.duplicate(" ", max(0, padding)) <>
      @colors.dim <> right_content <> @colors.reset
    )
    IO.puts(@colors.dim <> String.duplicate(@box.horizontal, 78) <> @colors.reset)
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
    IO.puts(@colors.label <> "#{label}:" <> @colors.reset <> " " <>
            @colors.value <> format_value(value) <> @colors.reset)
    :ok
  end

  @doc """
  Prints a success message.
  """
  @spec success(String.t()) :: :ok
  def success(message) do
    IO.puts(@colors.success <> "[OK] " <> message <> @colors.reset)
    :ok
  end

  @doc """
  Prints a warning message.
  """
  @spec warning(String.t()) :: :ok
  def warning(message) do
    IO.puts(@colors.warning <> "[!] " <> message <> @colors.reset)
    :ok
  end

  @doc """
  Prints an error message.
  """
  @spec error(String.t()) :: :ok
  def error(message) do
    IO.puts(@colors.error <> "[X] " <> message <> @colors.reset)
    :ok
  end

  @doc """
  Prints a dim/muted message.
  """
  @spec dim(String.t()) :: :ok
  def dim(message) do
    IO.puts(@colors.dim <> message <> @colors.reset)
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
    IO.puts(@colors.dim <> String.duplicate(@box.horizontal, 60) <> @colors.reset)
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
    color = cond do
      value >= 0.9 -> @colors.success
      value >= 0.7 -> @colors.accent
      value >= 0.5 -> @colors.warning
      true -> @colors.error
    end
    rounded = Float.round(value, 4) |> to_string()
    color <> rounded <> @colors.reset
  end
  def format_fitness(value), do: to_string(value)

  @doc """
  Formats a percentage change with + or - and color.
  """
  @spec format_change(float()) :: String.t()
  def format_change(value) when is_float(value) do
    sign = if value >= 0, do: "+", else: ""
    color = if value >= 0, do: @colors.success, else: @colors.error
    rounded = Float.round(value, 1) |> to_string()
    color <> sign <> rounded <> "%" <> @colors.reset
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
    {icon, color} = case state do
      :healthy -> {"[OK]", @colors.success}
      :running -> {"[>>]", @colors.success}
      :degraded -> {"[!]", @colors.warning}
      :warning -> {"[!]", @colors.warning}
      :offline -> {"[X]", @colors.error}
      :error -> {"[X]", @colors.error}
      :not_started -> {"[.]", @colors.dim}
      _ -> {"[?]", @colors.dim}
    end

    color <> icon <> @colors.reset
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
