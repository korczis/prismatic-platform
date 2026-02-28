defmodule Prismatic.CLI.Theme do
  @moduledoc """
  Centralized CLI theme configuration for Prismatic Platform.

  Provides a single source of truth for:
  - Color palette (ANSI colors)
  - ASCII art logos for each command
  - Box drawing characters
  - Branding text and taglines
  - Typography settings

  ## Usage

      alias Prismatic.CLI.Theme

      # Get color
      Theme.color(:primary)      # => "\\e[36m"
      Theme.color(:success)      # => "\\e[32m"

      # Get logo
      Theme.logo(:darwin)        # => ASCII art string
      Theme.logo(:mendel)        # => ASCII art string

      # Get branding
      Theme.branding(:darwin)    # => %{name: "DARWIN", tagline: "..."}

  ## Customization

  Themes can be extended by adding new logos and colors to the
  appropriate module attributes.
  """

  # ============================================================================
  # Color Palette
  # ============================================================================

  @colors %{
    # Primary brand colors
    primary: IO.ANSI.cyan(),
    secondary: IO.ANSI.magenta(),
    accent: IO.ANSI.yellow(),

    # Status colors
    success: IO.ANSI.green(),
    warning: IO.ANSI.yellow(),
    error: IO.ANSI.red(),
    info: IO.ANSI.blue(),

    # UI element colors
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
  # Branding Configuration
  # ============================================================================

  @branding %{
    darwin: %{
      name: "DARWINIZE",
      tagline: "Natural Selection Engine • IR/PVM Optimization",
      platform: "PRISMATIC PLATFORM"
    },
    mendel: %{
      name: "MENDELIZE",
      tagline: "Genetic Algorithm Engine • Evolutionary Computing",
      platform: "PRISMATIC PLATFORM"
    },
    mycelium: %{
      name: "MYCELIALIZE",
      tagline: "Mycelial Network • Pattern Propagation Engine",
      platform: "PRISMATIC PLATFORM"
    },
    evolve: %{
      name: "EVOLVE",
      tagline: "Six Sigma Quality • Living AIAD Ecosystem",
      platform: "PRISMATIC PLATFORM"
    },
    prismatic: %{
      name: "PRISMATIC",
      tagline: "Intelligence Platform • Multi-Domain OSINT • Advanced Analytics",
      platform: "PRISMATIC PLATFORM"
    }
  }

  # ============================================================================
  # ASCII Art Logos
  # ============================================================================

  @logos %{
    darwin: """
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
    """,
    mendel: """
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
    """,
    mycelium: """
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
    """,
    evolve: """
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
    """,
    prismatic: """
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
    """,
    heal: """
    ╔══════════════════════════════════════════════════════════════════════════╗
    ║  ██╗  ██╗███████╗ █████╗ ██╗                                             ║
    ║  ██║  ██║██╔════╝██╔══██╗██║                                             ║
    ║  ███████║█████╗  ███████║██║                                             ║
    ║  ██╔══██║██╔══╝  ██╔══██║██║                                             ║
    ║  ██║  ██║███████╗██║  ██║███████╗                                        ║
    ║  ╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝╚══════╝                                        ║
    ╠══════════════════════════════════════════════════════════════════════════╣
    ║  SEADF HEALING PROTOCOL • Self-Evolving Autonomous Development Framework ║
    ╚══════════════════════════════════════════════════════════════════════════╝
    """
  }

  # ============================================================================
  # Status Icons
  # ============================================================================

  @status_icons %{
    healthy: "[OK]",
    running: "[>>]",
    degraded: "[!]",
    warning: "[!]",
    offline: "[X]",
    error: "[X]",
    not_started: "[.]",
    unknown: "[?]"
  }

  # ============================================================================
  # Typography Configuration
  # ============================================================================

  @typography %{
    panel_width: 50,
    table_max_width: 76,
    header_width: 76,
    divider_width: 60,
    status_bar_width: 78
  }

  # ============================================================================
  # Public API - Colors
  # ============================================================================

  @doc """
  Returns the ANSI color code for the given color key.

  ## Available Colors

  - `:primary`, `:secondary`, `:accent` - Brand colors
  - `:success`, `:warning`, `:error`, `:info` - Status colors
  - `:border`, `:header`, `:label`, `:value`, `:dim` - UI elements
  - `:reset` - Reset to default

  ## Example

      Theme.color(:primary)   # => "\\e[36m"
      Theme.color(:success)   # => "\\e[32m"
  """
  @spec color(atom()) :: String.t()
  def color(key) when is_atom(key) do
    Map.get(@colors, key, @colors.reset)
  end

  @doc """
  Returns all available colors as a map.
  """
  @spec colors() :: map()
  def colors, do: @colors

  # ============================================================================
  # Public API - Box Drawing
  # ============================================================================

  @doc """
  Returns the box drawing character for the given key.

  ## Available Characters

  Single line: `:top_left`, `:top_right`, `:bottom_left`, `:bottom_right`,
               `:horizontal`, `:vertical`, `:t_down`, `:t_up`, `:t_right`,
               `:t_left`, `:cross`

  Double line: `:d_top_left`, `:d_top_right`, `:d_bottom_left`, `:d_bottom_right`,
               `:d_horizontal`, `:d_vertical`

  Progress: `:progress_full`, `:progress_partial`, `:progress_empty`

  ## Example

      Theme.box(:top_left)      # => "┌"
      Theme.box(:horizontal)    # => "─"
  """
  @spec box(atom()) :: String.t()
  def box(key) when is_atom(key) do
    Map.get(@box, key, " ")
  end

  @doc """
  Returns all box drawing characters as a map.
  """
  @spec box_chars() :: map()
  def box_chars, do: @box

  # ============================================================================
  # Public API - Logos
  # ============================================================================

  @doc """
  Returns the ASCII art logo for the given command.

  ## Available Logos

  - `:darwin` - Darwin evolution logo
  - `:mendel` - Mendel genetics logo
  - `:mycelium` - Mycelium network logo
  - `:evolve` - Evolve quality logo
  - `:prismatic` - Generic Prismatic logo

  ## Example

      Theme.logo(:darwin)   # => ASCII art string
  """
  @spec logo(atom()) :: String.t()
  def logo(key) when is_atom(key) do
    Map.get(@logos, key, @logos.prismatic)
  end

  @doc """
  Returns all available logos as a map.
  """
  @spec logos() :: map()
  def logos, do: @logos

  # ============================================================================
  # Public API - Branding
  # ============================================================================

  @doc """
  Returns branding information for the given command.

  ## Example

      Theme.branding(:darwin)
      # => %{name: "DARWINIZE", tagline: "...", platform: "PRISMATIC PLATFORM"}
  """
  @spec branding(atom()) :: map()
  def branding(key) when is_atom(key) do
    Map.get(@branding, key, @branding.prismatic)
  end

  @doc """
  Returns all branding configurations as a map.
  """
  @spec all_branding() :: map()
  def all_branding, do: @branding

  # ============================================================================
  # Public API - Status Icons
  # ============================================================================

  @doc """
  Returns the status icon for the given state.

  ## Available States

  - `:healthy`, `:running` - Success states
  - `:degraded`, `:warning` - Warning states
  - `:offline`, `:error` - Error states
  - `:not_started`, `:unknown` - Neutral states

  ## Example

      Theme.status_icon(:healthy)   # => "[OK]"
      Theme.status_icon(:error)     # => "[X]"
  """
  @spec status_icon(atom()) :: String.t()
  def status_icon(state) when is_atom(state) do
    Map.get(@status_icons, state, @status_icons.unknown)
  end

  @doc """
  Returns all status icons as a map.
  """
  @spec status_icons() :: map()
  def status_icons, do: @status_icons

  # ============================================================================
  # Public API - Typography
  # ============================================================================

  @doc """
  Returns the typography setting for the given key.

  ## Available Settings

  - `:panel_width` - Width of info panels (50)
  - `:table_max_width` - Maximum table width (76)
  - `:header_width` - Width of headers (76)
  - `:divider_width` - Width of dividers (60)
  - `:status_bar_width` - Width of status bar (78)

  ## Example

      Theme.typography(:panel_width)   # => 50
  """
  @spec typography(atom()) :: integer()
  def typography(key) when is_atom(key) do
    Map.get(@typography, key, 50)
  end

  @doc """
  Returns all typography settings as a map.
  """
  @spec typography_settings() :: map()
  def typography_settings, do: @typography

  # ============================================================================
  # Public API - Status Color Mapping
  # ============================================================================

  @doc """
  Returns the color for a given state.

  ## Example

      Theme.state_color(:healthy)   # => "\\e[32m" (green)
      Theme.state_color(:error)     # => "\\e[31m" (red)
  """
  @spec state_color(atom()) :: String.t()
  def state_color(state) when is_atom(state) do
    case state do
      :healthy -> @colors.success
      :running -> @colors.success
      :degraded -> @colors.warning
      :warning -> @colors.warning
      :offline -> @colors.error
      :error -> @colors.error
      :not_started -> @colors.dim
      _ -> @colors.dim
    end
  end
end
