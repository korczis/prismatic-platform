/**
 * LiveTranscription Hook - Real-time audio transcription for Phoenix LiveView
 *
 * Handles browser microphone capture, WebSocket streaming via Phoenix Channel,
 * real-time waveform visualization, and transcript rendering with auto-scroll.
 *
 * Architecture:
 *   LiveView (start/stop events)
 *     -> Hook (MediaRecorder + AudioContext)
 *       -> Phoenix Channel (audio:userId)
 *         -> PrismaticAudio.Session (STT Router)
 *           -> Channel push("transcription")
 *             -> Hook (render + pushEvent to LiveView)
 */
import { Socket } from 'phoenix';

// ============================================================================
// Constants
// ============================================================================

const CHUNK_INTERVAL_MS = 500;
const STATS_POLL_INTERVAL_MS = 5000;
const LEVEL_REPORT_INTERVAL_MS = 100;
const SPEAKING_THRESHOLD = 0.08;
const SPEAKING_DEBOUNCE_MS = 300;
const FFT_SIZE = 2048;
const SMOOTHING = 0.8;
const WAVEFORM_LINE_WIDTH = 2;
const WAVEFORM_BG_COLOR = '#111827';
const WAVEFORM_SILENT_COLOR = '#3b82f6';
const WAVEFORM_SPEAKING_COLOR = '#22c55e';
const WAVEFORM_CENTER_COLOR = '#374151';

// ============================================================================
// Audio Visualizer (inline for single-file deployment)
// ============================================================================

class WaveformVisualizer {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.audioContext = null;
    this.analyser = null;
    this.dataArray = null;
    this.animationId = null;
    this.isActive = false;
    this.isSpeaking = false;
    this.currentLevel = 0;

    // Callbacks
    this.onLevelChange = null;
    this.onSpeakingStart = null;
    this.onSpeakingStop = null;

    // Speaking debounce
    this._speakingTimeout = null;
    this._lastLevelReport = 0;
  }

  async start(mediaStream) {
    if (!mediaStream) {
      throw new Error('MediaStream is required');
    }

    try {
      this.audioContext = new (window.AudioContext || window.webkitAudioContext)();
      this.analyser = this.audioContext.createAnalyser();
      this.analyser.fftSize = FFT_SIZE;
      this.analyser.smoothingTimeConstant = SMOOTHING;

      const source = this.audioContext.createMediaStreamSource(mediaStream);
      source.connect(this.analyser);

      this.dataArray = new Uint8Array(this.analyser.frequencyBinCount);
      this._resizeCanvas();
      this.isActive = true;
      this._animate();

      return true;
    } catch (error) {
      console.error('[WaveformVisualizer] Failed to start:', error);
      return false;
    }
  }

  stop() {
    this.isActive = false;

    if (this.animationId) {
      cancelAnimationFrame(this.animationId);
      this.animationId = null;
    }

    if (this._speakingTimeout) {
      clearTimeout(this._speakingTimeout);
      this._speakingTimeout = null;
    }

    if (this.audioContext && this.audioContext.state !== 'closed') {
      this.audioContext.close().catch(() => {});
      this.audioContext = null;
    }

    if (this.canvas && this.ctx) {
      this.ctx.fillStyle = WAVEFORM_BG_COLOR;
      this.ctx.fillRect(0, 0, this.canvas.width, this.canvas.height);
    }
  }

  _animate() {
    if (!this.isActive) return;
    this.animationId = requestAnimationFrame(() => this._animate());

    this.analyser.getByteTimeDomainData(this.dataArray);
    const level = this._calculateLevel();
    this.currentLevel = level;

    // Throttled level reporting
    const now = performance.now();
    if (now - this._lastLevelReport >= LEVEL_REPORT_INTERVAL_MS) {
      this._lastLevelReport = now;
      if (this.onLevelChange) {
        this.onLevelChange(level);
      }
    }

    // Speaking detection with debounce
    const wasSpeaking = this.isSpeaking;
    const aboveThreshold = level > SPEAKING_THRESHOLD;

    if (aboveThreshold && !this.isSpeaking) {
      if (this._speakingTimeout) {
        clearTimeout(this._speakingTimeout);
        this._speakingTimeout = null;
      }
      this.isSpeaking = true;
      if (this.onSpeakingStart) this.onSpeakingStart();
    } else if (!aboveThreshold && this.isSpeaking) {
      if (!this._speakingTimeout) {
        this._speakingTimeout = setTimeout(() => {
          this.isSpeaking = false;
          this._speakingTimeout = null;
          if (this.onSpeakingStop) this.onSpeakingStop();
        }, SPEAKING_DEBOUNCE_MS);
      }
    }

    this._drawWaveform();
  }

  _calculateLevel() {
    let sum = 0;
    for (let i = 0; i < this.dataArray.length; i++) {
      const normalized = (this.dataArray[i] - 128) / 128;
      sum += normalized * normalized;
    }
    return Math.sqrt(sum / this.dataArray.length);
  }

  _drawWaveform() {
    const { width, height } = this.canvas;
    const ctx = this.ctx;

    ctx.fillStyle = WAVEFORM_BG_COLOR;
    ctx.fillRect(0, 0, width, height);

    // Center line
    ctx.strokeStyle = WAVEFORM_CENTER_COLOR;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, height / 2);
    ctx.lineTo(width, height / 2);
    ctx.stroke();

    // Waveform
    ctx.lineWidth = WAVEFORM_LINE_WIDTH;
    ctx.strokeStyle = this.isSpeaking ? WAVEFORM_SPEAKING_COLOR : WAVEFORM_SILENT_COLOR;
    ctx.beginPath();

    const sliceWidth = width / this.dataArray.length;
    let x = 0;

    for (let i = 0; i < this.dataArray.length; i++) {
      const v = this.dataArray[i] / 128.0;
      const y = (v * height) / 2;

      if (i === 0) {
        ctx.moveTo(x, y);
      } else {
        ctx.lineTo(x, y);
      }
      x += sliceWidth;
    }

    ctx.lineTo(width, height / 2);
    ctx.stroke();
  }

  _resizeCanvas() {
    const container = this.canvas.parentElement;
    if (container) {
      this.canvas.width = container.clientWidth;
      this.canvas.height = container.clientHeight || 100;
    }
  }
}

// ============================================================================
// Utility: Base64 encoding
// ============================================================================

function arrayBufferToBase64(buffer) {
  const bytes = new Uint8Array(buffer);
  const len = bytes.byteLength;
  // Process in chunks to avoid call stack overflow on large buffers
  const chunkSize = 8192;
  let binary = '';
  for (let offset = 0; offset < len; offset += chunkSize) {
    const end = Math.min(offset + chunkSize, len);
    const slice = bytes.subarray(offset, end);
    binary += String.fromCharCode.apply(null, slice);
  }
  return window.btoa(binary);
}

// ============================================================================
// LiveTranscription Hook
// ============================================================================

const LiveTranscriptionHook = {
  mounted() {
    this.socket = null;
    this.channel = null;
    this.mediaRecorder = null;
    this.mediaStream = null;
    this.visualizer = null;
    this.statsInterval = null;
    this.isRecording = false;
    this.provider = 'deepgram';
    this.language = 'en';

    // Transcript DOM rendering
    this.transcriptContainer = null;

    // --- LiveView event handlers ---

    this.handleEvent('start_live_transcription', ({ user_id, provider, language }) => {
      this.provider = provider || 'deepgram';
      this.language = language || 'en';
      this._startRecording(user_id);
    });

    this.handleEvent('stop_live_transcription', () => {
      this._stopRecording();
    });

    this.handleEvent('update_provider', ({ provider }) => {
      this.provider = provider;
      if (this.channel) {
        this.channel.push('config_update', { provider: provider })
          .receive('error', (err) => console.error('[LiveTranscription] Config update error:', err));
      }
    });

    this.handleEvent('update_language', ({ language }) => {
      this.language = language;
      if (this.channel) {
        this.channel.push('config_update', { language: language })
          .receive('error', (err) => console.error('[LiveTranscription] Config update error:', err));
      }
    });

    this.handleEvent('download_transcript', ({ text }) => {
      this._downloadTranscript(text);
    });
  },

  // --------------------------------------------------------------------------
  // Recording lifecycle
  // --------------------------------------------------------------------------

  async _startRecording(userId) {
    if (this.isRecording) {
      console.warn('[LiveTranscription] Already recording');
      return;
    }

    try {
      // 1. Request microphone access
      this.mediaStream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          sampleRate: 16000,
          channelCount: 1
        }
      });

      // 2. Connect Phoenix Channel
      this.socket = new Socket('/socket', {
        params: { token: window.userToken || '' }
      });
      this.socket.connect();

      this.channel = this.socket.channel(`audio:${userId}`, {
        provider: this.provider,
        language: this.language,
        client_type: 'live_transcription'
      });

      // Channel event handlers
      this.channel.on('transcription', (payload) => {
        this.pushEvent('transcription_result', {
          text: payload.text || '',
          confidence: payload.confidence || 0,
          provider: payload.provider || this.provider,
          latency_ms: payload.latency_ms || 0,
          language: payload.language || this.language,
          is_final: payload.is_final !== false
        });
        this._renderTranscriptSegment(payload);
      });

      this.channel.on('partial_transcription', (payload) => {
        this.pushEvent('partial_transcription', { text: payload.text || '' });
        this._renderPartialTranscript(payload.text || '');
      });

      this.channel.on('session_started', (payload) => {
        console.debug('[LiveTranscription] Session started:', payload.session_id);
      });

      this.channel.on('error', (payload) => {
        console.error('[LiveTranscription] Channel error:', payload);
        this.pushEvent('channel_error', { error: payload.reason || 'Channel error' });
      });

      // Join channel
      await new Promise((resolve, reject) => {
        this.channel.join()
          .receive('ok', () => {
            this.pushEvent('channel_joined', {});
            resolve();
          })
          .receive('error', (resp) => {
            reject(new Error(resp.reason || 'Failed to join channel'));
          })
          .receive('timeout', () => {
            reject(new Error('Channel join timed out'));
          });
      });

      // 3. Start MediaRecorder
      const mimeType = this._selectMimeType();
      this.mediaRecorder = new MediaRecorder(this.mediaStream, {
        mimeType: mimeType,
        audioBitsPerSecond: 16000
      });

      this.mediaRecorder.ondataavailable = async (event) => {
        if (event.data.size > 0 && this.channel) {
          try {
            const buffer = await event.data.arrayBuffer();
            const base64 = arrayBufferToBase64(buffer);
            this.channel.push('audio_chunk', { data: base64 })
              .receive('error', (err) => {
                console.error('[LiveTranscription] Chunk send error:', err);
              });
          } catch (error) {
            console.error('[LiveTranscription] Failed to process audio chunk:', error);
          }
        }
      };

      this.mediaRecorder.onerror = (event) => {
        console.error('[LiveTranscription] MediaRecorder error:', event.error);
        this.pushEvent('audio_error', { error: 'MediaRecorder error: ' + (event.error?.message || 'unknown') });
      };

      this.mediaRecorder.start(CHUNK_INTERVAL_MS);
      this.isRecording = true;

      // 4. Start waveform visualizer
      this._startVisualizer();

      // 5. Poll session stats
      this.statsInterval = setInterval(() => {
        if (this.channel) {
          this.channel.push('get_stats', {})
            .receive('ok', (stats) => {
              this.pushEvent('session_stats', stats);
            })
            .receive('error', () => {});
        }
      }, STATS_POLL_INTERVAL_MS);

      console.debug('[LiveTranscription] Recording started with provider:', this.provider);

    } catch (error) {
      console.error('[LiveTranscription] Failed to start recording:', error);
      this.pushEvent('audio_error', {
        error: this._friendlyErrorMessage(error)
      });
      this._stopRecording();
    }
  },

  _stopRecording() {
    this.isRecording = false;

    // Stop stats polling
    if (this.statsInterval) {
      clearInterval(this.statsInterval);
      this.statsInterval = null;
    }

    // Stop visualizer
    if (this.visualizer) {
      this.visualizer.stop();
      this.visualizer = null;
    }

    // Stop MediaRecorder
    if (this.mediaRecorder && this.mediaRecorder.state !== 'inactive') {
      try {
        this.mediaRecorder.stop();
      } catch (e) {
        // Already stopped
      }
      this.mediaRecorder = null;
    }

    // Release microphone
    if (this.mediaStream) {
      this.mediaStream.getTracks().forEach((track) => track.stop());
      this.mediaStream = null;
    }

    // Leave channel
    if (this.channel) {
      this.channel.leave();
      this.channel = null;
    }

    // Disconnect socket
    if (this.socket) {
      this.socket.disconnect();
      this.socket = null;
    }

    console.debug('[LiveTranscription] Recording stopped');
  },

  // --------------------------------------------------------------------------
  // Waveform visualization
  // --------------------------------------------------------------------------

  _startVisualizer() {
    // Wait for canvas to appear in DOM (it's conditionally rendered)
    const attemptStart = (retries) => {
      const canvas = document.getElementById('live-waveform-canvas');
      if (canvas && this.mediaStream) {
        this.visualizer = new WaveformVisualizer(canvas);

        this.visualizer.onLevelChange = (level) => {
          this.pushEvent('audio_level', { level: Math.round(level * 1000) / 1000 });
        };

        this.visualizer.onSpeakingStart = () => {
          this.pushEvent('speaking_start', {});
        };

        this.visualizer.onSpeakingStop = () => {
          this.pushEvent('speaking_stop', {});
        };

        this.visualizer.start(this.mediaStream);
      } else if (retries > 0) {
        setTimeout(() => attemptStart(retries - 1), 100);
      }
    };

    attemptStart(20); // Retry for up to 2 seconds
  },

  // --------------------------------------------------------------------------
  // Transcript DOM rendering (for smooth auto-scroll)
  // --------------------------------------------------------------------------

  _getTranscriptContainer() {
    if (!this.transcriptContainer) {
      this.transcriptContainer = document.getElementById('transcript-content');
    }
    return this.transcriptContainer;
  },

  _renderTranscriptSegment(payload) {
    const container = this._getTranscriptContainer();
    if (!container) return;

    // Remove partial indicator if present
    const partial = container.querySelector('[data-partial]');
    if (partial) partial.remove();

    // Create segment element
    const segment = document.createElement('div');
    segment.className = 'p-3 border border-gray-100 dark:border-gray-700 rounded-lg transition-colors';

    const providerName = this._providerDisplayName(payload.provider);
    const providerClass = this._providerBadgeClass(payload.provider);
    const confidence = Math.round((payload.confidence || 0) * 100);
    const latency = payload.latency_ms || 0;
    const time = new Date().toLocaleTimeString('en-US', { hour12: false });

    segment.innerHTML = `
      <div class="flex items-center justify-between mb-1.5">
        <div class="flex items-center space-x-2">
          <span class="px-1.5 py-0.5 text-xs font-medium rounded ${providerClass}">${providerName}</span>
          <span class="text-xs text-gray-400 dark:text-gray-500">${time}</span>
        </div>
        <div class="flex items-center space-x-3 text-xs text-gray-400 dark:text-gray-500">
          <span title="Confidence">${confidence}%</span>
          <span title="Latency">${latency}ms</span>
        </div>
      </div>
      <p class="text-sm text-gray-900 dark:text-white leading-relaxed">${this._escapeHtml(payload.text || '')}</p>
    `;

    container.appendChild(segment);
    container.scrollTop = container.scrollHeight;
  },

  _renderPartialTranscript(text) {
    const container = this._getTranscriptContainer();
    if (!container) return;

    let partial = container.querySelector('[data-partial]');
    if (!partial) {
      partial = document.createElement('div');
      partial.setAttribute('data-partial', 'true');
      partial.className = 'p-3 bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg';
      container.appendChild(partial);
    }

    partial.innerHTML = `<p class="text-sm text-blue-800 dark:text-blue-200 italic">${this._escapeHtml(text)}</p>`;
    container.scrollTop = container.scrollHeight;
  },

  // --------------------------------------------------------------------------
  // Helpers
  // --------------------------------------------------------------------------

  _selectMimeType() {
    const candidates = [
      'audio/webm;codecs=opus',
      'audio/webm',
      'audio/ogg;codecs=opus',
      'audio/mp4'
    ];

    for (const mime of candidates) {
      if (MediaRecorder.isTypeSupported(mime)) {
        console.debug('[LiveTranscription] Using MIME type:', mime);
        return mime;
      }
    }

    console.warn('[LiveTranscription] No preferred MIME type supported, using default');
    return '';
  },

  _friendlyErrorMessage(error) {
    if (error.name === 'NotAllowedError' || error.name === 'PermissionDeniedError') {
      return 'Microphone access denied. Please allow microphone access in your browser settings.';
    }
    if (error.name === 'NotFoundError' || error.name === 'DevicesNotFoundError') {
      return 'No microphone found. Please connect a microphone and try again.';
    }
    if (error.name === 'NotReadableError' || error.name === 'TrackStartError') {
      return 'Microphone is in use by another application. Please close other apps using the microphone.';
    }
    if (error.name === 'OverconstrainedError') {
      return 'Microphone does not support the requested audio settings.';
    }
    if (error.message && error.message.includes('join')) {
      return 'Failed to connect to audio server. Please check your connection and try again.';
    }
    return error.message || 'An unexpected error occurred. Please try again.';
  },

  _providerDisplayName(provider) {
    const names = {
      deepgram: 'Deepgram',
      assembly_ai: 'AssemblyAI',
      whisper_local: 'Whisper Local'
    };
    return names[provider] || provider || 'Unknown';
  },

  _providerBadgeClass(provider) {
    const classes = {
      deepgram: 'bg-blue-100 text-blue-800 dark:bg-blue-900/40 dark:text-blue-200',
      assembly_ai: 'bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-200',
      whisper_local: 'bg-purple-100 text-purple-800 dark:bg-purple-900/40 dark:text-purple-200'
    };
    return classes[provider] || 'bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200';
  },

  _escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
  },

  _downloadTranscript(text) {
    const blob = new Blob([text], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `transcript-${new Date().toISOString().slice(0, 19).replace(/[T:]/g, '-')}.txt`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  },

  // --------------------------------------------------------------------------
  // Lifecycle cleanup
  // --------------------------------------------------------------------------

  destroyed() {
    this._stopRecording();
  }
};

export { LiveTranscriptionHook };
export default LiveTranscriptionHook;
