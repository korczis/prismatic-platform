/**
 * StreamingChat - LiveView Hooks for Real-time LLM Streaming
 *
 * Provides smooth typing animation for streaming LLM responses
 * with Phoenix Channel integration.
 *
 * Features:
 * - Smooth character-by-character typing effect
 * - Token buffering for natural feel
 * - Stream interruption support
 * - Auto-scroll during streaming
 * - Visual streaming indicators
 * - Error handling and recovery
 */

import { Socket } from 'phoenix';

// Token buffer configuration
const BUFFER_FLUSH_INTERVAL = 16; // ~60fps
const CHAR_DELAY_MS = 10; // Milliseconds between characters
const MIN_BUFFER_SIZE = 3; // Minimum tokens before flushing

/**
 * StreamingResponse Hook
 *
 * Attaches to a streaming response container and handles
 * real-time token delivery with smooth typing animation.
 *
 * Usage:
 * <div id="streaming-response" phx-hook="StreamingResponse"
 *      data-session-id={@session_id}>
 *   {@streaming_content}
 * </div>
 */
export const StreamingResponse = {
  mounted() {
    this.sessionId = this.el.dataset.sessionId;
    this.content = '';
    this.displayedContent = '';
    this.tokenBuffer = [];
    this.isAnimating = false;
    this.animationFrame = null;
    this.charIndex = 0;

    // Initialize Phoenix Channel for streaming
    this.initChannel();

    // Handle stream events from LiveView
    this.handleEvent('stream_start', () => {
      this.resetState();
      this.el.classList.add('streaming');
    });

    this.handleEvent('stream_token', ({ token }) => {
      this.bufferToken(token);
    });

    this.handleEvent('stream_complete', () => {
      this.flushBuffer();
      this.el.classList.remove('streaming');
    });

    this.handleEvent('stream_error', ({ error }) => {
      this.handleError(error);
    });

    // Handle stop button from LiveView
    this.handleEvent('stop_stream', () => {
      if (this.channel) {
        this.channel.push('stop_stream', {});
      }
    });
  },

  initChannel() {
    // Get socket from global liveSocket if available
    if (window.liveSocket && window.liveSocket.socket) {
      this.socket = window.liveSocket.socket;
    } else {
      // Create new socket connection
      const csrfToken = document.querySelector("meta[name='csrf-token']")?.getAttribute('content');
      this.socket = new Socket('/socket', { params: { token: csrfToken } });
      this.socket.connect();
    }

    // Join streaming channel
    this.channel = this.socket.channel(`streaming:${this.sessionId}`, {});

    this.channel.on('stream_token', ({ token }) => {
      this.bufferToken(token);
    });

    this.channel.on('stream_complete', ({ response, usage }) => {
      this.flushBuffer();
      this.pushEvent('streaming_complete', { response, usage });
    });

    this.channel.on('stream_error', ({ error }) => {
      this.handleError(error);
    });

    this.channel.on('stream_stopped', ({ reason }) => {
      this.flushBuffer();
      this.pushEvent('streaming_stopped', { reason });
    });

    this.channel.join()
      .receive('ok', () => {
        console.debug('[StreamingChat] Joined streaming channel:', this.sessionId);
      })
      .receive('error', (err) => {
        console.error('[StreamingChat] Failed to join channel:', err);
      });
  },

  bufferToken(token) {
    this.tokenBuffer.push(token);
    this.content += token;

    // Start animation if not already running
    if (!this.isAnimating) {
      this.startTypingAnimation();
    }
  },

  startTypingAnimation() {
    if (this.isAnimating) return;

    this.isAnimating = true;

    const animate = () => {
      if (this.charIndex < this.content.length) {
        // Calculate how many characters to add this frame
        const charsToAdd = Math.ceil((this.content.length - this.charIndex) / 10);
        const nextIndex = Math.min(this.charIndex + charsToAdd, this.content.length);

        // Update displayed content
        this.displayedContent = this.content.substring(0, nextIndex);
        this.charIndex = nextIndex;

        // Update DOM
        this.updateDisplay();

        // Auto-scroll
        this.scrollToBottom();

        // Continue animation
        this.animationFrame = requestAnimationFrame(animate);
      } else {
        this.isAnimating = false;
        this.animationFrame = null;
      }
    };

    this.animationFrame = requestAnimationFrame(animate);
  },

  updateDisplay() {
    // Find or create the content element
    let contentEl = this.el.querySelector('.streaming-content');
    if (!contentEl) {
      contentEl = document.createElement('div');
      contentEl.className = 'streaming-content';
      this.el.appendChild(contentEl);
    }

    // Update with typing cursor
    contentEl.innerHTML = this.escapeHtml(this.displayedContent) +
      '<span class="typing-cursor"></span>';
  },

  flushBuffer() {
    // Immediately display all remaining content
    this.displayedContent = this.content;
    this.charIndex = this.content.length;
    this.tokenBuffer = [];

    // Cancel any ongoing animation
    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame);
      this.animationFrame = null;
    }
    this.isAnimating = false;

    // Final update without cursor
    let contentEl = this.el.querySelector('.streaming-content');
    if (contentEl) {
      contentEl.innerHTML = this.escapeHtml(this.displayedContent);
    }
  },

  resetState() {
    this.content = '';
    this.displayedContent = '';
    this.tokenBuffer = [];
    this.charIndex = 0;
    this.isAnimating = false;

    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame);
      this.animationFrame = null;
    }

    // Clear display
    let contentEl = this.el.querySelector('.streaming-content');
    if (contentEl) {
      contentEl.innerHTML = '';
    }
  },

  handleError(error) {
    console.error('[StreamingChat] Stream error:', error);
    this.flushBuffer();
    this.el.classList.remove('streaming');
    this.el.classList.add('streaming-error');
    this.pushEvent('streaming_error', { error });
  },

  scrollToBottom() {
    const container = this.el.closest('.chat-messages, #chat-messages, [data-scroll-container]');
    if (container) {
      container.scrollTop = container.scrollHeight;
    }
  },

  escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
  },

  destroyed() {
    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame);
    }

    if (this.channel) {
      this.channel.leave();
    }
  }
};

/**
 * StreamingIndicator Hook
 *
 * Visual indicator showing streaming state with animated dots.
 *
 * Usage:
 * <div phx-hook="StreamingIndicator" class="hidden" data-active="false">
 *   <span>AI is thinking</span>
 * </div>
 */
export const StreamingIndicator = {
  mounted() {
    this.handleEvent('set_streaming', ({ active }) => {
      this.setActive(active);
    });
  },

  setActive(active) {
    if (active) {
      this.el.classList.remove('hidden');
      this.el.dataset.active = 'true';
    } else {
      this.el.classList.add('hidden');
      this.el.dataset.active = 'false';
    }
  }
};

/**
 * StreamingStopButton Hook
 *
 * Stop button that interrupts active streams.
 *
 * Usage:
 * <button phx-hook="StreamingStopButton" data-session-id={@session_id}>
 *   Stop
 * </button>
 */
export const StreamingStopButton = {
  mounted() {
    this.sessionId = this.el.dataset.sessionId;

    this.el.addEventListener('click', () => {
      this.pushEvent('stop_streaming', {});
    });
  }
};

/**
 * ChatStreamingContainer Hook
 *
 * Main container hook for chat interfaces with streaming support.
 * Handles channel lifecycle and coordinates between LiveView and channels.
 *
 * Usage:
 * <div phx-hook="ChatStreamingContainer"
 *      data-session-id={@session_id}
 *      data-provider={@provider}>
 * </div>
 */
export const ChatStreamingContainer = {
  mounted() {
    this.sessionId = this.el.dataset.sessionId;
    this.provider = this.el.dataset.provider || 'openai';
    this.channel = null;
    this.socket = null;
    this.streamContent = '';
    this.isStreaming = false;

    // Initialize channel connection
    this.initChannel();

    // Handle streaming request from LiveView
    this.handleEvent('request_stream', (params) => {
      this.startStream(params);
    });

    // Handle stop request from LiveView
    this.handleEvent('stop_stream', () => {
      this.stopStream();
    });
  },

  initChannel() {
    // Get or create socket
    const csrfToken = document.querySelector("meta[name='csrf-token']")?.getAttribute('content');

    if (window.streamingSocket) {
      this.socket = window.streamingSocket;
    } else {
      this.socket = new Socket('/socket', {
        params: { token: csrfToken }
      });
      this.socket.connect();
      window.streamingSocket = this.socket;
    }

    // Join streaming channel
    this.channel = this.socket.channel(`streaming:${this.sessionId}`, {});

    // Handle incoming tokens
    this.channel.on('stream_token', ({ token }) => {
      this.streamContent += token;
      this.pushEvent('stream_token_received', { token, content: this.streamContent });
    });

    // Handle stream completion
    this.channel.on('stream_complete', ({ response, usage }) => {
      this.isStreaming = false;
      this.pushEvent('stream_completed', { response, usage });
      this.streamContent = '';
    });

    // Handle stream start
    this.channel.on('stream_start', ({ stream_ref }) => {
      this.isStreaming = true;
      this.streamContent = '';
      this.pushEvent('stream_started', { stream_ref });
    });

    // Handle errors
    this.channel.on('stream_error', ({ error }) => {
      this.isStreaming = false;
      this.pushEvent('stream_error_received', { error });
      this.streamContent = '';
    });

    // Handle stop
    this.channel.on('stream_stopped', ({ reason }) => {
      this.isStreaming = false;
      this.pushEvent('stream_stopped', { reason, partial_content: this.streamContent });
      this.streamContent = '';
    });

    // Join channel
    this.channel.join()
      .receive('ok', () => {
        console.debug('[ChatStreamingContainer] Connected to streaming channel');
        this.pushEvent('channel_connected', {});
      })
      .receive('error', (err) => {
        console.error('[ChatStreamingContainer] Channel join failed:', err);
        this.pushEvent('channel_error', { error: err });
      });
  },

  startStream(params) {
    if (this.isStreaming) {
      console.warn('[ChatStreamingContainer] Already streaming, ignoring request');
      return;
    }

    const { prompt, model, temperature, max_tokens } = params;

    this.channel.push('start_stream', {
      prompt,
      model: model || 'gpt-4o',
      provider: this.provider,
      temperature: temperature || 0.7,
      max_tokens: max_tokens || 2000
    })
      .receive('error', (err) => {
        console.error('[ChatStreamingContainer] Start stream failed:', err);
        this.pushEvent('stream_error_received', { error: err.reason || 'Failed to start stream' });
      });
  },

  stopStream() {
    if (!this.isStreaming) {
      console.warn('[ChatStreamingContainer] Not streaming, nothing to stop');
      return;
    }

    this.channel.push('stop_stream', {})
      .receive('error', (err) => {
        console.error('[ChatStreamingContainer] Stop stream failed:', err);
      });
  },

  destroyed() {
    if (this.channel) {
      this.channel.leave();
    }
  }
};

/**
 * TypewriterEffect Hook
 *
 * Smooth typewriter animation for displaying streaming text.
 * Can be used standalone without channel integration.
 *
 * Usage:
 * <div phx-hook="TypewriterEffect"
 *      data-speed="30"
 *      data-content={@streaming_content}>
 * </div>
 */
export const TypewriterEffect = {
  mounted() {
    this.speed = parseInt(this.el.dataset.speed) || 30;
    this.content = this.el.dataset.content || '';
    this.displayedLength = 0;
    this.animationFrame = null;
    this.lastTime = 0;

    // Watch for content changes
    this.handleEvent('update_content', ({ content }) => {
      this.content = content;
      this.startAnimation();
    });

    // Initial animation if content exists
    if (this.content) {
      this.startAnimation();
    }
  },

  startAnimation() {
    if (this.animationFrame) return;

    this.lastTime = performance.now();

    const animate = (currentTime) => {
      const deltaTime = currentTime - this.lastTime;

      // Calculate characters to add based on speed
      const charsToAdd = Math.floor(deltaTime / this.speed);

      if (charsToAdd > 0 && this.displayedLength < this.content.length) {
        this.displayedLength = Math.min(
          this.displayedLength + charsToAdd,
          this.content.length
        );
        this.lastTime = currentTime;
        this.updateDisplay();
      }

      if (this.displayedLength < this.content.length) {
        this.animationFrame = requestAnimationFrame(animate);
      } else {
        this.animationFrame = null;
        // Remove cursor when done
        this.el.classList.remove('typing');
      }
    };

    this.el.classList.add('typing');
    this.animationFrame = requestAnimationFrame(animate);
  },

  updateDisplay() {
    const displayText = this.content.substring(0, this.displayedLength);
    this.el.textContent = displayText;
  },

  destroyed() {
    if (this.animationFrame) {
      cancelAnimationFrame(this.animationFrame);
    }
  }
};

// CSS for typing animations (injected once)
if (typeof document !== 'undefined' && !document.getElementById('streaming-chat-styles')) {
  const style = document.createElement('style');
  style.id = 'streaming-chat-styles';
  style.textContent = `
    /* Typing cursor animation */
    .typing-cursor {
      display: inline-block;
      width: 2px;
      height: 1em;
      background-color: currentColor;
      margin-left: 2px;
      animation: blink 1s step-end infinite;
      vertical-align: text-bottom;
    }

    @keyframes blink {
      0%, 50% { opacity: 1; }
      51%, 100% { opacity: 0; }
    }

    /* Streaming container states */
    .streaming {
      position: relative;
    }

    .streaming::after {
      content: '';
      position: absolute;
      bottom: -2px;
      left: 0;
      width: 100%;
      height: 2px;
      background: linear-gradient(90deg,
        transparent,
        rgba(59, 130, 246, 0.5),
        transparent
      );
      animation: stream-indicator 1.5s ease-in-out infinite;
    }

    @keyframes stream-indicator {
      0% { transform: translateX(-100%); }
      100% { transform: translateX(100%); }
    }

    .streaming-error {
      border-color: rgb(239, 68, 68) !important;
    }

    /* Typing indicator dots */
    .typing-indicator {
      display: inline-flex;
      gap: 4px;
      padding: 8px 12px;
    }

    .typing-indicator span {
      width: 6px;
      height: 6px;
      border-radius: 50%;
      background-color: rgba(156, 163, 175, 0.6);
      animation: typing-dot 1.4s ease-in-out infinite;
    }

    .typing-indicator span:nth-child(2) {
      animation-delay: 0.2s;
    }

    .typing-indicator span:nth-child(3) {
      animation-delay: 0.4s;
    }

    @keyframes typing-dot {
      0%, 60%, 100% { transform: translateY(0); }
      30% { transform: translateY(-4px); }
    }

    /* Stop button pulse when streaming */
    .streaming-active .stop-button {
      animation: pulse-red 2s ease-in-out infinite;
    }

    @keyframes pulse-red {
      0%, 100% { box-shadow: 0 0 0 0 rgba(239, 68, 68, 0.4); }
      50% { box-shadow: 0 0 0 8px rgba(239, 68, 68, 0); }
    }
  `;
  document.head.appendChild(style);
}

// Export all hooks
export default {
  StreamingResponse,
  StreamingIndicator,
  StreamingStopButton,
  ChatStreamingContainer,
  TypewriterEffect
};
