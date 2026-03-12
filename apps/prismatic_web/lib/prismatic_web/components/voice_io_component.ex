defmodule PrismaticWeb.Components.VoiceIOComponent do
  @moduledoc """
  Voice I/O component integrating VoiceIO Hook with AudioChannel.

  This component bridges the existing Flowbite PTT UI with the VoiceIO
  JavaScript hook for real-time voice capture and streaming to AudioChannel.

  ## Integration

  - Uses `phx-hook="VoiceIO"` to attach the VoiceIO hook
  - Provides `data-*` attributes for hook configuration
  - Renders Flowbite-compliant UI with `data-voice-*` selectors

  ## Features

  - PTT button with visual states (idle/recording/processing/error)
  - Real-time waveform visualization
  - Recording timer
  - Transcript display
  - Auto-send toggle
  - Connection status indicator
  - Error display

  ## Usage

      <.voice_io
        session_id={@voice_session_id}
        current_channel={@current_channel}
        auto_send={@auto_send_voice}
      />
  """

  use PrismaticWeb, :html

  @doc """
  Renders the complete Voice I/O interface.

  ## Attributes

    * `session_id` (string, required) - Unique voice session ID for AudioChannel
    * `current_channel` (string) - Current IRC channel for auto-send
    * `auto_send` (boolean) - Auto-send transcript to channel
    * `class` (string) - Additional CSS classes
  """
  attr :session_id, :string, required: true
  attr :current_channel, :string, default: nil
  attr :auto_send, :boolean, default: false
  attr :class, :string, default: ""

  @spec voice_io(term()) :: term()
  def voice_io(assigns) do
    ~H"""
    <div
      id="voice-io-container"
      class={[
        "flex flex-col space-y-3 p-4 bg-white/[0.03] rounded-lg border border-white/5",
        @class
      ]}
      phx-hook="VoiceIO"
      data-session-id={@session_id}
      data-current-channel={@current_channel}
      data-auto-send={to_string(@auto_send)}
    >
      <!-- Connection Status -->
      <div class="flex items-center justify-between text-sm">
        <div class="flex items-center gap-2">
          <.icon name="hero-microphone" class="w-4 h-4 text-gray-400" />
          <span class="font-medium text-gray-300">Voice I/O</span>
        </div>
        <span
          data-voice-status
          class="text-sm text-yellow-400"
        >
          Connecting...
        </span>
      </div>
      
    <!-- PTT Button + Waveform Container -->
      <div class="flex items-center gap-3">
        <!-- Push-to-Talk Button -->
        <button
          type="button"
          data-voice-ptt
          class="flex-shrink-0 p-4 rounded-full bg-blue-600 hover:bg-blue-700 text-white transition-all duration-200 focus:outline-none focus:ring-4 focus:ring-blue-500/50 active:scale-95 bg-blue-600 hover:bg-blue-700 focus:ring-blue-500/30"
          title="Hold to record"
          aria-label="Press and hold to record audio"
        >
          <.icon name="hero-microphone" class="w-6 h-6" />
        </button>
        
    <!-- Waveform Container (shown during recording) -->
        <div
          data-voice-waveform-container
          class="hidden flex-1 h-12 bg-white/10 rounded-lg overflow-hidden relative"
        >
          <div
            data-voice-waveform
            class="h-full bg-blue-500 transition-all duration-100 ease-out"
            style="width: 0%"
          >
          </div>
        </div>
        
    <!-- Recording Indicator + Timer -->
        <div
          data-voice-recording
          class="hidden flex items-center gap-2 text-red-400"
        >
          <!-- Pulsing red dot -->
          <span class="relative flex h-3 w-3">
            <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-400 opacity-75"></span>
            <span class="relative inline-flex rounded-full h-3 w-3 bg-red-500"></span>
          </span>
          <!-- Timer -->
          <span data-voice-timer class="text-sm font-mono font-medium">0:00</span>
        </div>
        
    <!-- Playing Indicator -->
        <div
          data-voice-playing
          class="hidden flex items-center gap-2 text-green-400"
        >
          <.icon name="hero-speaker-wave" class="w-5 h-5 animate-pulse" />
          <span class="text-sm font-medium">Playing...</span>
        </div>
      </div>
      
    <!-- Transcript Display -->
      <div class="min-h-[60px] max-h-[120px] overflow-y-auto p-3 bg-gray-950 rounded-lg border border-white/5">
        <p
          data-voice-transcript
          class="text-sm text-gray-300 italic empty:after:content-['Transcript_will_appear_here...'] empty:text-gray-400 empty:text-gray-500"
        >
        </p>
      </div>
      
    <!-- Settings Row -->
      <div class="flex items-center justify-between">
        <!-- Auto-send Toggle -->
        <label class="flex items-center gap-2 cursor-pointer group">
          <input
            type="checkbox"
            data-voice-auto-send
            checked={@auto_send}
            class="w-4 h-4 text-blue-600 bg-white/5 border-white/10 rounded focus:ring-blue-500/50 ring-offset-gray-950 focus:ring-4 bg-white/5 border-white/5"
          />
          <span class="text-sm text-gray-300 group-hover:text-white group-hover:text-white transition-colors">
            Auto-send to {@current_channel || "current channel"}
          </span>
        </label>
        
    <!-- Clear Transcript Button -->
        <button
          type="button"
          phx-click="clear_transcript"
          class="text-sm text-gray-500 hover:text-gray-300 transition-colors underline decoration-dotted"
        >
          Clear
        </button>
      </div>
      
    <!-- Error Display -->
      <div
        data-voice-error
        class="hidden p-3 bg-red-50 bg-red-500/20 text-red-300 rounded-lg text-sm flex items-start gap-2"
      >
        <.icon name="hero-exclamation-triangle" class="w-5 h-5 flex-shrink-0 mt-0.5" />
        <p class="flex-1 leading-tight"></p>
      </div>
    </div>
    """
  end

  @doc """
  Renders compact voice button for chat input integration.

  Designed to sit next to the send button in chat interface.

  ## Examples

      <.voice_button
        session_id={@voice_session_id}
        current_channel={@current_channel}
      />
  """
  attr :session_id, :string, required: true
  attr :current_channel, :string, default: nil
  attr :auto_send, :boolean, default: false
  attr :disabled, :boolean, default: false

  @spec voice_button(term()) :: term()
  def voice_button(assigns) do
    ~H"""
    <div
      id={"voice-button-#{@session_id}"}
      class="inline-flex items-center"
      phx-hook="VoiceIO"
      data-session-id={@session_id}
      data-current-channel={@current_channel}
      data-auto-send={to_string(@auto_send)}
    >
      <button
        type="button"
        data-voice-ptt
        disabled={@disabled}
        class={[
          "p-2 rounded-lg transition-all duration-200",
          "bg-gray-500/10 text-gray-300 hover:bg-gray-200",
          "bg-white/5 text-gray-300 hover:bg-white/5",
          "focus:outline-none focus:ring-4 focus:ring-blue-500",
          "active:scale-95",
          @disabled && "opacity-50 cursor-not-allowed"
        ]}
        title="Hold to record"
        aria-label="Voice input"
      >
        <.icon name="hero-microphone" class="w-5 h-5" />
      </button>
      
    <!-- Hidden transcript display for compact mode -->
      <div class="hidden" data-voice-transcript></div>
      <div class="hidden" data-voice-error></div>
      <div class="hidden" data-voice-recording></div>
      <div class="hidden" data-voice-playing></div>
      <div class="hidden" data-voice-waveform-container>
        <div data-voice-waveform></div>
      </div>
      <span class="hidden" data-voice-timer></span>
      <span class="hidden" data-voice-status></span>
    </div>
    """
  end
end
