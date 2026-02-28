/**
 * VoiceIO Hook - Voice Input/Output for LiveView Chat
 *
 * Phase 1: Mock implementation with WebAudio capture
 * Phase 2+: Real STT/TTS integration
 *
 * Features:
 * - Push-to-talk mic capture
 * - Binary audio streaming to AudioChannel
 * - Real-time waveform visualization
 * - Mock transcript display (Phase 1)
 * - TTS playback preparation (Phase 2+)
 */

import { Socket } from 'phoenix';

export const VoiceIO = {
  // ========== Lifecycle ==========

  mounted() {
    console.debug('[VoiceIO] Hook mounted', {
      sessionId: this.el.dataset.sessionId,
      autoSend: this.el.dataset.autoSend
    });

    this.initializeState();
    this.setupSocket();
    this.attachDOMListeners();
  },

  destroyed() {
    console.debug('[VoiceIO] Hook destroyed');
    this.cleanup();
  },

  // ========== State Initialization ==========

  initializeState() {
    this.state = {
      recording: false,
      playing: false,
      autoSend: this.el.dataset.autoSend === 'true',
      sessionId: this.el.dataset.sessionId,
      currentChannel: this.el.dataset.currentChannel || null
    };

    // Recording
    this.mediaRecorder = null;
    this.audioStream = null;
    this.audioChunks = [];
    this.recordingStartTime = null;
    this.recordingTimerInterval = null;

    // Playback (Phase 2+)
    this.ttsQueue = [];
    this.isPlayingTTS = false;
    this.audioContext = null;
    this.currentSource = null;

    // Waveform
    this.analyser = null;
    this.dataArray = null;
    this.animationFrameId = null;

    console.debug('[VoiceIO] State initialized', this.state);
  },

  // ========== Phoenix Socket & Channel ==========

  setupSocket() {
    if (!this.state.sessionId) {
      console.error('[VoiceIO] No session ID provided');
      return;
    }

    // Create dedicated socket for audio channel
    // Note: We could reuse window.liveSocket, but separate socket
    // gives us more control over audio-specific settings
    this.socket = new Socket('/socket', {
      params: { token: window.userToken || 'dev_token' },
      logger: (kind, msg, data) => {
        console.debug(`[Socket ${kind}]`, msg, data);
      }
    });

    this.socket.connect();

    // Join audio channel
    this.channel = this.socket.channel(`audio:${this.state.sessionId}`, {
      client_type: 'web',
      capabilities: ['opus', 'pcm_s16le']
    });

    this.channel.join()
      .receive('ok', (resp) => {
        console.debug('[VoiceIO] Channel joined successfully', resp);
        this.updateConnectionStatus('connected');
      })
      .receive('error', (resp) => {
        console.error('[VoiceIO] Channel join failed', resp);
        this.updateConnectionStatus('error');
        this.showError('Failed to connect to voice server');
      })
      .receive('timeout', () => {
        console.error('[VoiceIO] Channel join timeout');
        this.updateConnectionStatus('error');
        this.showError('Connection timeout');
      });

    this.setupChannelHandlers();
  },

  setupChannelHandlers() {
    // Server confirmed recording started
    this.channel.on('mic:started', (payload) => {
      console.debug('[VoiceIO] Server confirmed mic started', payload);
    });

    // Server confirmed recording stopped
    this.channel.on('mic:stopped', (payload) => {
      console.debug('[VoiceIO] Server confirmed mic stopped', payload);
    });

    // Transcript received from STT
    this.channel.on('transcript', (payload) => {
      console.debug('[VoiceIO] Transcript received', payload);
      this.handleTranscript(payload);
    });

    // TTS audio chunk (Phase 2+)
    this.channel.on('tts:chunk', (payload) => {
      console.debug('[VoiceIO] TTS chunk received', {
        size: payload.audio?.byteLength,
        final: payload.final
      });
      // Phase 2: this.enqueueTTSChunk(payload);
    });

    // Error from server
    this.channel.on('error', (payload) => {
      console.error('[VoiceIO] Server error', payload);
      this.showError(payload.message || 'Server error occurred');
    });
  },

  // ========== DOM Event Listeners ==========

  attachDOMListeners() {
    const pttButton = this.el.querySelector('[data-voice-ptt]');
    const autoSendToggle = this.el.querySelector('[data-voice-auto-send]');

    if (!pttButton) {
      console.error('[VoiceIO] PTT button not found in template');
      return;
    }

    // Push-to-talk: Hold to record
    pttButton.addEventListener('mousedown', (e) => {
      e.preventDefault();
      this.startRecording();
    });

    pttButton.addEventListener('mouseup', (e) => {
      e.preventDefault();
      this.stopRecording();
    });

    pttButton.addEventListener('touchstart', (e) => {
      e.preventDefault();
      this.startRecording();
    });

    pttButton.addEventListener('touchend', (e) => {
      e.preventDefault();
      this.stopRecording();
    });

    // Prevent context menu on long press
    pttButton.addEventListener('contextmenu', (e) => {
      e.preventDefault();
    });

    // Auto-send toggle
    if (autoSendToggle) {
      autoSendToggle.addEventListener('change', (e) => {
        this.state.autoSend = e.target.checked;
        console.debug('[VoiceIO] Auto-send toggled', this.state.autoSend);
      });
    }

    // Store references for cleanup
    this._pttButton = pttButton;
    this._autoSendToggle = autoSendToggle;
  },

  // ========== Recording ==========

  async startRecording() {
    if (this.state.recording) {
      console.warn('[VoiceIO] Already recording');
      return;
    }

    console.debug('[VoiceIO] Starting recording...');

    try {
      // Request microphone access
      this.audioStream = await navigator.mediaDevices.getUserMedia({
        audio: {
          channelCount: 1,
          sampleRate: 16000,
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true
        }
      });

      console.debug('[VoiceIO] Mic access granted');

      // Get best supported MIME type
      const mimeType = this.getBestMimeType();
      console.debug('[VoiceIO] Using MIME type:', mimeType);

      // Create MediaRecorder
      this.mediaRecorder = new MediaRecorder(this.audioStream, {
        mimeType: mimeType,
        audioBitsPerSecond: 32000 // 32kbps for speech
      });

      // Setup event handlers
      this.mediaRecorder.ondataavailable = (event) => {
        if (event.data.size > 0) {
          this.audioChunks.push(event.data);
          this.streamAudioChunk(event.data);
        }
      };

      this.mediaRecorder.onstop = () => {
        console.debug('[VoiceIO] MediaRecorder stopped', {
          chunks: this.audioChunks.length,
          totalSize: this.audioChunks.reduce((acc, chunk) => acc + chunk.size, 0)
        });
        this.finalizeRecording();
      };

      this.mediaRecorder.onerror = (error) => {
        console.error('[VoiceIO] MediaRecorder error', error);
        this.showError('Recording error occurred');
      };

      // Start recording with 100ms chunks
      this.mediaRecorder.start(100);
      this.state.recording = true;
      this.recordingStartTime = Date.now();

      // Setup waveform visualization
      this.setupWaveformAnalysis();

      // Update UI
      this.updateRecordingUI(true);
      this.startRecordingTimer();

      // Notify server
      this.channel.push('mic:start', {
        codec: mimeType,
        sample_rate: 16000,
        timestamp: this.recordingStartTime
      });

      console.debug('[VoiceIO] Recording started successfully');
    } catch (error) {
      console.error('[VoiceIO] Failed to start recording', error);

      let errorMessage = 'Failed to access microphone';
      if (error.name === 'NotAllowedError') {
        errorMessage = 'Microphone access denied. Please enable permissions.';
      } else if (error.name === 'NotFoundError') {
        errorMessage = 'No microphone found';
      }

      this.showError(errorMessage);
      this.updateRecordingUI(false);
    }
  },

  stopRecording() {
    if (!this.state.recording || !this.mediaRecorder) {
      return;
    }

    console.debug('[VoiceIO] Stopping recording...');

    try {
      this.mediaRecorder.stop();
      this.state.recording = false;

      // Stop waveform animation
      if (this.animationFrameId) {
        cancelAnimationFrame(this.animationFrameId);
        this.animationFrameId = null;
      }

      // Stop audio tracks
      if (this.audioStream) {
        this.audioStream.getTracks().forEach((track) => track.stop());
        this.audioStream = null;
      }

      // Update UI
      this.updateRecordingUI(false);
      this.stopRecordingTimer();

      // Notify server
      this.channel.push('mic:stop', {
        timestamp: Date.now(),
        duration: Date.now() - this.recordingStartTime
      });

      console.debug('[VoiceIO] Recording stopped successfully');
    } catch (error) {
      console.error('[VoiceIO] Error stopping recording', error);
      this.showError('Failed to stop recording');
    }
  },

  getBestMimeType() {
    const types = [
      'audio/webm;codecs=opus',
      'audio/webm',
      'audio/ogg;codecs=opus',
      'audio/mp4'
    ];

    for (const type of types) {
      if (MediaRecorder.isTypeSupported(type)) {
        return type;
      }
    }

    console.warn('[VoiceIO] No preferred MIME type supported, using default');
    return '';
  },

  async streamAudioChunk(blob) {
    try {
      const arrayBuffer = await blob.arrayBuffer();

      this.channel.push('mic:chunk', {
        audio: arrayBuffer,
        timestamp: Date.now(),
        sequence: this.audioChunks.length
      });
    } catch (error) {
      console.error('[VoiceIO] Failed to stream chunk', error);
    }
  },

  finalizeRecording() {
    // All chunks already streamed during recording
    // Clear for next recording
    this.audioChunks = [];
    this.recordingStartTime = null;
  },

  // ========== Waveform Visualization ==========

  setupWaveformAnalysis() {
    if (!this.audioStream) return;

    try {
      // Create AudioContext if needed
      if (!this.audioContext) {
        const AudioContextClass = window.AudioContext || window.webkitAudioContext;
        this.audioContext = new AudioContextClass({ sampleRate: 16000 });
      }

      // Create analyser
      this.analyser = this.audioContext.createAnalyser();
      this.analyser.fftSize = 256;
      this.analyser.smoothingTimeConstant = 0.8;

      const bufferLength = this.analyser.frequencyBinCount;
      this.dataArray = new Uint8Array(bufferLength);

      // Connect stream to analyser
      const source = this.audioContext.createMediaStreamSource(this.audioStream);
      source.connect(this.analyser);

      // Start visualization
      this.animateWaveform();
    } catch (error) {
      console.error('[VoiceIO] Waveform setup failed', error);
    }
  },

  animateWaveform() {
    if (!this.state.recording) return;

    this.analyser.getByteFrequencyData(this.dataArray);

    // Calculate average level
    const average = this.dataArray.reduce((a, b) => a + b) / this.dataArray.length;
    const level = Math.min(100, (average / 255) * 100);

    // Update UI
    this.updateWaveformLevel(level);

    // Continue animation
    this.animationFrameId = requestAnimationFrame(() => this.animateWaveform());
  },

  updateWaveformLevel(level) {
    const waveformBar = this.el.querySelector('[data-voice-waveform]');
    if (!waveformBar) return;

    waveformBar.style.width = `${level}%`;

    // Color based on level
    if (level < 30) {
      waveformBar.className = 'h-full bg-blue-500 transition-all duration-100';
    } else if (level < 70) {
      waveformBar.className = 'h-full bg-green-500 transition-all duration-100';
    } else {
      waveformBar.className = 'h-full bg-yellow-500 transition-all duration-100';
    }
  },

  // ========== UI Updates ==========

  updateRecordingUI(recording) {
    const pttButton = this._pttButton;
    const recordingIndicator = this.el.querySelector('[data-voice-recording]');
    const waveformContainer = this.el.querySelector('[data-voice-waveform-container]');

    if (pttButton) {
      if (recording) {
        pttButton.classList.add('bg-red-600', 'ring-4', 'ring-red-300');
        pttButton.classList.remove('bg-blue-600', 'hover:bg-blue-700');
      } else {
        pttButton.classList.remove('bg-red-600', 'ring-4', 'ring-red-300');
        pttButton.classList.add('bg-blue-600', 'hover:bg-blue-700');
      }
    }

    if (recordingIndicator) {
      recordingIndicator.classList.toggle('hidden', !recording);
    }

    if (waveformContainer) {
      waveformContainer.classList.toggle('hidden', !recording);
    }
  },

  startRecordingTimer() {
    const timerEl = this.el.querySelector('[data-voice-timer]');
    if (!timerEl) return;

    this.recordingTimerInterval = setInterval(() => {
      const elapsed = Date.now() - this.recordingStartTime;
      const seconds = Math.floor(elapsed / 1000);
      const minutes = Math.floor(seconds / 60);
      const secs = seconds % 60;

      timerEl.textContent = `${minutes}:${secs.toString().padStart(2, '0')}`;
    }, 100);
  },

  stopRecordingTimer() {
    if (this.recordingTimerInterval) {
      clearInterval(this.recordingTimerInterval);
      this.recordingTimerInterval = null;
    }

    const timerEl = this.el.querySelector('[data-voice-timer]');
    if (timerEl) {
      timerEl.textContent = '0:00';
    }
  },

  updateConnectionStatus(status) {
    const statusEl = this.el.querySelector('[data-voice-status]');
    if (!statusEl) return;

    const statusMap = {
      connected: { color: 'green', text: 'Connected' },
      connecting: { color: 'yellow', text: 'Connecting...' },
      error: { color: 'red', text: 'Connection Error' },
      disconnected: { color: 'gray', text: 'Disconnected' }
    };

    const config = statusMap[status] || statusMap.disconnected;

    statusEl.className = `text-sm text-${config.color}-600`;
    statusEl.textContent = config.text;
  },

  // ========== Transcript Handling ==========

  handleTranscript(payload) {
    const { text, confidence, final, source } = payload;

    console.debug('[VoiceIO] Processing transcript', { text, confidence, final, source });

    // Update transcript display
    const transcriptEl = this.el.querySelector('[data-voice-transcript]');
    if (transcriptEl) {
      transcriptEl.textContent = text;
      transcriptEl.classList.toggle('opacity-60', !final);
    }

    // Auto-send if enabled and transcript is final
    if (this.state.autoSend && final && this.state.currentChannel) {
      console.debug('[VoiceIO] Auto-sending to channel', this.state.currentChannel);

      // Push event to LiveView
      this.pushEvent('voice_send_message', {
        channel: this.state.currentChannel,
        text: text
      });

      // Clear transcript after send
      setTimeout(() => {
        if (transcriptEl) {
          transcriptEl.textContent = '';
        }
      }, 2000);
    }
  },

  // ========== Error Display ==========

  showError(message) {
    console.error('[VoiceIO] Showing error:', message);

    const errorEl = this.el.querySelector('[data-voice-error]');
    if (errorEl) {
      errorEl.textContent = message;
      errorEl.classList.remove('hidden');

      setTimeout(() => {
        errorEl.classList.add('hidden');
      }, 5000);
    }

    // Also notify LiveView
    this.pushEvent('voice_error', {
      message: message
    });
  },

  // ========== Cleanup ==========

  cleanup() {
    console.debug('[VoiceIO] Cleaning up resources');

    // Stop recording if active
    if (this.state.recording) {
      this.stopRecording();
    }

    // Clear queues
    this.audioChunks = [];
    this.ttsQueue = [];

    // Close channel
    if (this.channel) {
      this.channel.leave();
      this.channel = null;
    }

    // Disconnect socket
    if (this.socket) {
      this.socket.disconnect();
      this.socket = null;
    }

    // Close audio context
    if (this.audioContext && this.audioContext.state !== 'closed') {
      this.audioContext.close();
      this.audioContext = null;
    }

    // Clear intervals
    if (this.recordingTimerInterval) {
      clearInterval(this.recordingTimerInterval);
    }

    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
    }

    console.debug('[VoiceIO] Cleanup complete');
  }
};
