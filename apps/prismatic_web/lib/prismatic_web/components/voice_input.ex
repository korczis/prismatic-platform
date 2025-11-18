defmodule PrismaticWeb.Components.VoiceInput do
  @moduledoc """
  Flowbite-compliant Push-to-Talk (PTT) voice input components for LLM chat interface.

  This module provides comprehensive voice input UI following Flowbite design system:
  - PTT button with visual state indicators
  - Real-time audio level meter
  - Recording timer and status badges
  - Voice settings panel
  - Auto-send and auto-play controls
  - Audio playback indicators

  ## Features

  - **PTT Button**: Square mic button with idle/recording/processing/error states
  - **Visual Feedback**: Pulsing animations, color states, timer display
  - **Audio Level Meter**: Real-time waveform visualization
  - **Settings Panel**: Voice configuration (auto-send, auto-play, language, voice)
  - **Accessibility**: ARIA labels, keyboard navigation (Space/Enter for PTT)
  - **Mobile Responsive**: Touch-friendly design with proper sizing

  ## Flowbite Compliance

  - Uses official Flowbite button, badge, toggle components
  - Follows TailwindCSS v4 conventions
  - Consistent color palette (indigo primary, emerald success, red error)
  - Proper spacing standards (p-6, gap-4, etc.)
  - No inline styles - all utility classes
  """

  use PrismaticWeb, :html

  @doc """
  Renders the PTT (Push-to-Talk) button with state indicators.

  ## States

  - `:idle` - Gray mic icon, ready to record
  - `:recording` - Red dot, timer, pulsing animation
  - `:processing` - Spinner, "Processing..." text
  - `:error` - Red mic icon with error tooltip

  ## Examples

      <.ptt_button
        state={@voice_state}
        recording_duration={@recording_duration}
        error_message={@error_message}
      />

  ## Attributes

    * `state` (atom) - Current state: :idle | :recording | :processing | :error
    * `recording_duration` (integer) - Recording duration in seconds (for timer display)
    * `error_message` (string) - Error message to display in tooltip
    * `disabled` (boolean) - Whether button is disabled
    * `size` (string) - Button size: "sm" | "md" | "lg" (default: "md")
  """
  attr :state, :atom, default: :idle
  attr :recording_duration, :integer, default: 0
  attr :error_message, :string, default: nil
  attr :disabled, :boolean, default: false
  attr :size, :string, default: "md"

  @spec ptt_button(term()) :: term()
  def ptt_button(assigns) do
    ~H"""
    <div class="relative inline-flex items-center">
      <!-- Main PTT Button -->
      <button
        type="button"
        phx-click="toggle_voice_recording"
        disabled={@disabled}
        aria-label={ptt_aria_label(@state)}
        class={[
          ptt_button_classes(@state, @size),
          "transition-all duration-200 focus:outline-none focus:ring-4",
          @disabled && "opacity-50 cursor-not-allowed"
        ]}
      >
        <!-- Icon based on state -->
        <%= case @state do %>
          <% :idle -> %>
            <.icon name="hero-microphone" class={icon_size_class(@size)} />
          <% :recording -> %>
            <!-- Recording: Pulsing mic icon -->
            <.icon
              name="hero-microphone"
              class={Enum.join([icon_size_class(@size), "animate-pulse"], " ")}
            />
          <% :processing -> %>
            <!-- Processing: Spinner -->
            <.icon
              name="hero-arrow-path"
              class={Enum.join([icon_size_class(@size), "animate-spin"], " ")}
            />
          <% :error -> %>
            <!-- Error: Mic with X -->
            <.icon name="hero-microphone" class={icon_size_class(@size)} />
        <% end %>
        
    <!-- Recording indicator dot (absolute positioned) -->
        <%= if @state == :recording do %>
          <span class="absolute -top-1 -right-1 flex h-3 w-3">
            <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-400 opacity-75"></span>
            <span class="relative inline-flex rounded-full h-3 w-3 bg-red-500"></span>
          </span>
        <% end %>
      </button>
      
    <!-- Recording Timer Badge -->
      <%= if @state == :recording do %>
        <div class="absolute -top-10 left-1/2 transform -translate-x-1/2">
          <span class="inline-flex items-center gap-1.5 px-3 py-1 bg-red-100 text-red-800 text-xs font-medium rounded-full border border-red-200 shadow-sm">
            <span class="flex h-2 w-2">
              <span class="animate-ping absolute inline-flex h-2 w-2 rounded-full bg-red-400 opacity-75"></span>
              <span class="relative inline-flex rounded-full h-2 w-2 bg-red-500"></span>
            </span>
            <span class="font-mono">{format_duration(@recording_duration)}</span>
          </span>
        </div>
      <% end %>
      
    <!-- Processing Badge -->
      <%= if @state == :processing do %>
        <div class="absolute -top-10 left-1/2 transform -translate-x-1/2">
          <span class="inline-flex items-center gap-2 px-3 py-1 bg-indigo-100 text-indigo-800 text-xs font-medium rounded-full border border-indigo-200 shadow-sm">
            <.icon name="hero-arrow-path" class="w-3 h-3 animate-spin" />
            <span>Processing...</span>
          </span>
        </div>
      <% end %>
      
    <!-- Error Tooltip -->
      <%= if @state == :error && @error_message do %>
        <div
          role="tooltip"
          class="absolute bottom-full left-1/2 transform -translate-x-1/2 mb-2 z-10"
        >
          <div class="bg-red-50 text-red-800 text-xs rounded-lg py-2 px-3 shadow-lg border border-red-200 max-w-xs">
            <div class="flex items-start gap-2">
              <.icon name="hero-exclamation-circle" class="w-4 h-4 flex-shrink-0 mt-0.5" />
              <p class="leading-tight">{@error_message}</p>
            </div>
          </div>
          <!-- Arrow -->
          <div class="absolute top-full left-1/2 transform -translate-x-1/2 -mt-1">
            <div class="border-8 border-transparent border-t-red-200"></div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders audio level meter (waveform visualization) during recording.

  ## Examples

      <.audio_level_meter level={@audio_level} active={@recording} />

  ## Attributes

    * `level` (float) - Audio level 0.0 to 1.0
    * `active` (boolean) - Whether actively recording
    * `bars` (integer) - Number of bars to display (default: 5)
  """
  attr :level, :float, default: 0.0
  attr :active, :boolean, default: false
  attr :bars, :integer, default: 5

  @spec audio_level_meter(term()) :: term()
  def audio_level_meter(assigns) do
    ~H"""
    <div class="inline-flex items-center gap-1 h-8">
      <%= for i <- 1..@bars do %>
        <div class={[
          "w-1 rounded-full transition-all duration-75",
          audio_bar_height(i, @bars, @level),
          if(@active, do: "bg-indigo-500", else: "bg-gray-300")
        ]}>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders voice settings panel with auto-send toggle, language, and voice selection.

  ## Examples

      <.voice_settings
        auto_send={@auto_send}
        auto_play={@auto_play}
        language={@language}
        voice={@voice}
      />

  ## Attributes

    * `auto_send` (boolean) - Auto-send message after STT
    * `auto_play` (boolean) - Auto-play AI responses
    * `language` (string) - Selected language code
    * `voice` (string) - Selected voice ID
    * `open` (boolean) - Whether settings panel is open
  """
  attr :auto_send, :boolean, default: false
  attr :auto_play, :boolean, default: false
  attr :language, :string, default: "en-US"
  attr :voice, :string, default: "default"
  attr :open, :boolean, default: false

  @spec voice_settings(term()) :: term()
  def voice_settings(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 shadow-lg",
      "transition-all duration-200",
      unless(@open, do: "hidden")
    ]}>
      <!-- Header -->
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Voice Settings</h3>
          <button
            type="button"
            phx-click="close_voice_settings"
            class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 transition-colors"
          >
            <.icon name="hero-x-mark" class="w-5 h-5" />
          </button>
        </div>
      </div>
      
    <!-- Settings Content -->
      <div class="p-6 space-y-6">
        <!-- Auto-send Toggle -->
        <div class="flex items-center justify-between">
          <div class="flex-1">
            <label
              for="auto-send-toggle"
              class="text-sm font-medium text-gray-900 dark:text-white"
            >
              Auto-send after transcription
            </label>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
              Automatically send message when speech-to-text completes
            </p>
          </div>
          <label class="relative inline-flex items-center cursor-pointer ml-4">
            <input
              type="checkbox"
              id="auto-send-toggle"
              checked={@auto_send}
              phx-click="toggle_auto_send"
              class="sr-only peer"
            />
            <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-indigo-300 dark:peer-focus:ring-indigo-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full rtl:peer-checked:after:-translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-indigo-600">
            </div>
          </label>
        </div>
        
    <!-- Auto-play Toggle -->
        <div class="flex items-center justify-between">
          <div class="flex-1">
            <label
              for="auto-play-toggle"
              class="text-sm font-medium text-gray-900 dark:text-white"
            >
              Auto-play AI responses
            </label>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
              Automatically play text-to-speech for AI responses
            </p>
          </div>
          <label class="relative inline-flex items-center cursor-pointer ml-4">
            <input
              type="checkbox"
              id="auto-play-toggle"
              checked={@auto_play}
              phx-click="toggle_auto_play"
              class="sr-only peer"
            />
            <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-indigo-300 dark:peer-focus:ring-indigo-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full rtl:peer-checked:after:-translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:start-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-indigo-600">
            </div>
          </label>
        </div>
        
    <!-- Language Selection -->
        <div>
          <label
            for="language-select"
            class="block text-sm font-medium text-gray-900 dark:text-white mb-2"
          >
            Language
          </label>
          <select
            id="language-select"
            phx-change="update_language"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
          >
            <option value="en-US" selected={@language == "en-US"}>English (US)</option>
            <option value="en-GB" selected={@language == "en-GB"}>English (UK)</option>
            <option value="es-ES" selected={@language == "es-ES"}>Spanish</option>
            <option value="fr-FR" selected={@language == "fr-FR"}>French</option>
            <option value="de-DE" selected={@language == "de-DE"}>German</option>
            <option value="cs-CZ" selected={@language == "cs-CZ"}>Czech</option>
          </select>
        </div>
        
    <!-- Voice Selection -->
        <div>
          <label
            for="voice-select"
            class="block text-sm font-medium text-gray-900 dark:text-white mb-2"
          >
            Voice
          </label>
          <select
            id="voice-select"
            phx-change="update_voice"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
          >
            <option value="default" selected={@voice == "default"}>Default</option>
            <option value="alloy" selected={@voice == "alloy"}>Alloy</option>
            <option value="echo" selected={@voice == "echo"}>Echo</option>
            <option value="fable" selected={@voice == "fable"}>Fable</option>
            <option value="onyx" selected={@voice == "onyx"}>Onyx</option>
            <option value="nova" selected={@voice == "nova"}>Nova</option>
            <option value="shimmer" selected={@voice == "shimmer"}>Shimmer</option>
          </select>
        </div>
      </div>
      
    <!-- Footer Actions -->
      <div class="px-6 py-4 bg-gray-50 dark:bg-gray-700 border-t border-gray-200 dark:border-gray-700 rounded-b-lg">
        <div class="flex items-center justify-end gap-3">
          <button
            type="button"
            phx-click="reset_voice_settings"
            class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:outline-none focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700"
          >
            Reset to Defaults
          </button>
          <button
            type="button"
            phx-click="close_voice_settings"
            class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-indigo-300 dark:bg-indigo-600 dark:hover:bg-indigo-700 dark:focus:ring-indigo-800"
          >
            Done
          </button>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders audio playback indicator for AI response bubbles.

  ## Examples

      <.audio_playback_indicator playing={@is_playing} />

  ## Attributes

    * `playing` (boolean) - Whether audio is currently playing
    * `size` (string) - Icon size: "sm" | "md" | "lg"
  """
  attr :playing, :boolean, default: false
  attr :size, :string, default: "sm"

  @spec audio_playback_indicator(term()) :: term()
  def audio_playback_indicator(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="toggle_audio_playback"
      class={[
        "inline-flex items-center justify-center rounded-full transition-all duration-200",
        "hover:bg-gray-100 dark:hover:bg-gray-700",
        playback_size_class(@size)
      ]}
      aria-label={if @playing, do: "Pause audio", else: "Play audio"}
    >
      <%= if @playing do %>
        <!-- Pause icon with animation bars -->
        <div class="flex items-center gap-0.5">
          <div class="w-0.5 h-3 bg-indigo-600 dark:bg-indigo-400 animate-pulse"></div>
          <div class="w-0.5 h-3 bg-indigo-600 dark:bg-indigo-400 animate-pulse delay-75"></div>
          <div class="w-0.5 h-3 bg-indigo-600 dark:bg-indigo-400 animate-pulse delay-150"></div>
        </div>
      <% else %>
        <!-- Speaker icon -->
        <.icon
          name="hero-speaker-wave"
          class={Enum.join(["text-gray-500 dark:text-gray-400", icon_size_class(@size)], " ")}
        />
      <% end %>
    </button>
    """
  end

  @doc """
  Renders compact PTT button for chat input integration.

  Designed to sit next to the send button in the chat input component.

  ## Examples

      <.ptt_input_button
        state={@voice_state}
        recording_duration={@recording_duration}
        show_meter={@show_meter}
        audio_level={@audio_level}
      />
  """
  attr :state, :atom, default: :idle
  attr :recording_duration, :integer, default: 0
  attr :show_meter, :boolean, default: false
  attr :audio_level, :float, default: 0.0
  attr :disabled, :boolean, default: false

  @spec ptt_input_button(term()) :: term()
  def ptt_input_button(assigns) do
    ~H"""
    <div class="flex items-center gap-2">
      <!-- Audio Level Meter (shows during recording) -->
      <%= if @show_meter && @state == :recording do %>
        <.audio_level_meter level={@audio_level} active={true} bars={5} />
      <% end %>
      
    <!-- PTT Button -->
      <.ptt_button
        state={@state}
        recording_duration={@recording_duration}
        disabled={@disabled}
        size="md"
      />
      
    <!-- Voice Settings Trigger -->
      <button
        type="button"
        phx-click="open_voice_settings"
        class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 transition-colors rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700"
        aria-label="Voice settings"
      >
        <.icon name="hero-cog-6-tooth" class="w-4 h-4" />
      </button>
    </div>
    """
  end

  # Private helper functions

  defp ptt_button_classes(:idle, size) do
    [
      base_button_class(size),
      "bg-gray-100 text-gray-600 hover:bg-gray-200",
      "dark:bg-gray-700 dark:text-gray-300 dark:hover:bg-gray-600",
      "focus:ring-gray-300 dark:focus:ring-gray-600"
    ]
  end

  defp ptt_button_classes(:recording, size) do
    [
      base_button_class(size),
      "bg-red-100 text-red-600 hover:bg-red-200",
      "dark:bg-red-900 dark:text-red-300 dark:hover:bg-red-800",
      "focus:ring-red-300 dark:focus:ring-red-800"
    ]
  end

  defp ptt_button_classes(:processing, size) do
    [
      base_button_class(size),
      "bg-indigo-100 text-indigo-600",
      "dark:bg-indigo-900 dark:text-indigo-300",
      "focus:ring-indigo-300 dark:focus:ring-indigo-800",
      "cursor-wait"
    ]
  end

  defp ptt_button_classes(:error, size) do
    [
      base_button_class(size),
      "bg-red-100 text-red-600 hover:bg-red-200",
      "dark:bg-red-900 dark:text-red-300 dark:hover:bg-red-800",
      "focus:ring-red-300 dark:focus:ring-red-800"
    ]
  end

  defp base_button_class("sm"), do: "inline-flex items-center justify-center p-2 rounded-lg font-medium"
  defp base_button_class("md"), do: "inline-flex items-center justify-center p-3 rounded-lg font-medium"
  defp base_button_class("lg"), do: "inline-flex items-center justify-center p-4 rounded-lg font-medium"

  defp icon_size_class("sm"), do: "w-4 h-4"
  defp icon_size_class("md"), do: "w-5 h-5"
  defp icon_size_class("lg"), do: "w-6 h-6"
  defp icon_size_class(_), do: "w-5 h-5"

  defp playback_size_class("sm"), do: "w-6 h-6"
  defp playback_size_class("md"), do: "w-8 h-8"
  defp playback_size_class("lg"), do: "w-10 h-10"
  defp playback_size_class(_), do: "w-6 h-6"

  defp ptt_aria_label(:idle), do: "Press to start recording"
  defp ptt_aria_label(:recording), do: "Recording... Press to stop"
  defp ptt_aria_label(:processing), do: "Processing audio..."
  defp ptt_aria_label(:error), do: "Recording error"

  defp format_duration(seconds) when seconds < 60 do
    "#{String.pad_leading(Integer.to_string(seconds), 2, "0")}s"
  end

  defp format_duration(seconds) do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(Integer.to_string(secs), 2, "0")}"
  end

  defp audio_bar_height(index, total_bars, level) do
    # Calculate bar height based on position and audio level
    base_height = "h-2"
    position_factor = index / total_bars
    level_factor = level * position_factor

    cond do
      level_factor > 0.8 -> "h-8"
      level_factor > 0.6 -> "h-6"
      level_factor > 0.4 -> "h-5"
      level_factor > 0.2 -> "h-4"
      level_factor > 0.1 -> "h-3"
      true -> base_height
    end
  end
end
