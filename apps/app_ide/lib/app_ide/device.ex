defmodule AppIde.Device do
  @moduledoc """
  Device detection and adaptive UI configuration.

  Analyzes the User-Agent header and viewport dimensions to determine
  device class and optimize the IDE experience accordingly.

  ## Device Classes

  - `:mobile` - Phones (viewport < 640px)
  - `:tablet` - Tablets (viewport 640px-1023px)
  - `:desktop` - Desktops and laptops (viewport >= 1024px)

  ## Adaptive Behavior

  Each device class triggers different UI defaults:

  | Feature              | Mobile        | Tablet         | Desktop        |
  |---------------------|---------------|----------------|----------------|
  | Sidebar             | Hidden        | Collapsible    | Visible        |
  | Terminal            | Hidden        | Collapsed      | Visible        |
  | Claude Panel        | Full overlay  | Side panel     | Side panel     |
  | File tree           | Drawer        | Sidebar        | Sidebar        |
  | Tap targets         | 44px min      | 44px min       | Standard       |
  | Keyboard shortcuts  | Hidden        | Shown on hover | Shown          |
  """

  @type device_class :: :mobile | :tablet | :desktop
  @type device_info :: %{
          class: device_class(),
          touch_enabled: boolean(),
          viewport_width: pos_integer() | nil,
          user_agent: String.t(),
          is_ios: boolean(),
          is_android: boolean(),
          supports_hover: boolean()
        }
  @type ui_defaults :: %{
          sidebar_collapsed: boolean(),
          terminal_visible: boolean(),
          terminal_expanded: boolean(),
          claude_panel_mode: :overlay | :side | :hidden,
          show_shortcuts: boolean(),
          show_activity_bar: boolean(),
          file_tree_mode: :drawer | :sidebar,
          min_tap_target_px: pos_integer(),
          font_size_base: String.t()
        }

  @mobile_patterns [
    ~r/iPhone/i,
    ~r/iPod/i,
    ~r/Android.*Mobile/i,
    ~r/Windows Phone/i,
    ~r/BlackBerry/i,
    ~r/Opera Mini/i,
    ~r/IEMobile/i
  ]

  @tablet_patterns [
    ~r/iPad/i,
    ~r/Android(?!.*Mobile)/i,
    ~r/Tablet/i,
    ~r/Kindle/i,
    ~r/Silk/i
  ]

  @doc """
  Detects device information from a User-Agent string.

  Returns a map with device class, touch capability, and platform details.
  """
  @spec detect(String.t()) :: device_info()
  def detect(user_agent) when is_binary(user_agent) do
    class = classify(user_agent)

    %{
      class: class,
      touch_enabled: class in [:mobile, :tablet],
      viewport_width: nil,
      user_agent: user_agent,
      is_ios: ios?(user_agent),
      is_android: android?(user_agent),
      supports_hover: class == :desktop
    }
  end

  @doc """
  Classifies a User-Agent string into a device class.
  """
  @spec classify(String.t()) :: device_class()
  def classify(user_agent) when is_binary(user_agent) do
    cond do
      mobile?(user_agent) -> :mobile
      tablet?(user_agent) -> :tablet
      true -> :desktop
    end
  end

  @doc """
  Returns UI defaults for the given device class.

  These defaults are applied during LiveView mount to optimize
  the initial layout for the detected device.
  """
  @spec ui_defaults(device_class()) :: ui_defaults()
  def ui_defaults(:mobile) do
    %{
      sidebar_collapsed: true,
      terminal_visible: false,
      terminal_expanded: false,
      claude_panel_mode: :overlay,
      show_shortcuts: false,
      show_activity_bar: false,
      file_tree_mode: :drawer,
      min_tap_target_px: 44,
      font_size_base: "text-sm"
    }
  end

  def ui_defaults(:tablet) do
    %{
      sidebar_collapsed: true,
      terminal_visible: true,
      terminal_expanded: false,
      claude_panel_mode: :side,
      show_shortcuts: false,
      show_activity_bar: true,
      file_tree_mode: :sidebar,
      min_tap_target_px: 44,
      font_size_base: "text-sm"
    }
  end

  def ui_defaults(:desktop) do
    %{
      sidebar_collapsed: false,
      terminal_visible: true,
      terminal_expanded: false,
      claude_panel_mode: :side,
      show_shortcuts: false,
      show_activity_bar: true,
      file_tree_mode: :sidebar,
      min_tap_target_px: 32,
      font_size_base: "text-[13px]"
    }
  end

  @doc """
  Updates device info with viewport dimensions from the client.

  The viewport width may override the UA-based classification when
  a desktop browser is resized to mobile width.
  """
  @spec with_viewport(device_info(), pos_integer()) :: device_info()
  def with_viewport(info, viewport_width)
      when is_integer(viewport_width) and viewport_width > 0 do
    viewport_class =
      cond do
        viewport_width < 640 -> :mobile
        viewport_width < 1024 -> :tablet
        true -> :desktop
      end

    # Use the smaller (more constrained) class
    effective_class =
      if priority(viewport_class) < priority(info.class) do
        viewport_class
      else
        info.class
      end

    %{info | viewport_width: viewport_width, class: effective_class}
  end

  @doc """
  Checks if the device is a mobile phone.
  """
  @spec mobile?(String.t()) :: boolean()
  def mobile?(user_agent) do
    Enum.any?(@mobile_patterns, &Regex.match?(&1, user_agent))
  end

  @doc """
  Checks if the device is a tablet.
  """
  @spec tablet?(String.t()) :: boolean()
  def tablet?(user_agent) do
    Enum.any?(@tablet_patterns, &Regex.match?(&1, user_agent))
  end

  @doc """
  Checks if the device runs iOS.
  """
  @spec ios?(String.t()) :: boolean()
  def ios?(user_agent) do
    Regex.match?(~r/iPhone|iPad|iPod/i, user_agent)
  end

  @doc """
  Checks if the device runs Android.
  """
  @spec android?(String.t()) :: boolean()
  def android?(user_agent) do
    Regex.match?(~r/Android/i, user_agent)
  end

  # Priority ordering: mobile (0) < tablet (1) < desktop (2)
  @spec priority(device_class()) :: non_neg_integer()
  defp priority(:mobile), do: 0
  defp priority(:tablet), do: 1
  defp priority(:desktop), do: 2
end
