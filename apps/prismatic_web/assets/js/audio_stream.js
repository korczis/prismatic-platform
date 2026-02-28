/**
 * AudioStream - Browser microphone integration for real-time STT
 * 
 * Handles:
 * - Microphone access via getUserMedia
 * - Audio encoding (Opus via MediaRecorder)
 * - WebSocket streaming to Phoenix Channel
 * - Transcription result display
 */

export class AudioStream {
  constructor(socket, userId) {
    this.socket = socket;
    this.userId = userId;
    this.channel = null;
    this.mediaRecorder = null;
    this.stream = null;
    this.isRecording = false;
    this.onTranscription = null;
    this.onError = null;
  }

  async start() {
    try {
      // Request microphone access
      this.stream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          sampleRate: 16000
        }
      });

      // Join audio channel
      this.channel = this.socket.channel(`audio:${this.userId}`, {});
      
      await new Promise((resolve, reject) => {
        this.channel.join()
          .receive("ok", () => resolve())
          .receive("error", (resp) => reject(resp));
      });

      // Set up channel event handlers
      this.setupChannelHandlers();

      // Start MediaRecorder with Opus encoding
      this.mediaRecorder = new MediaRecorder(this.stream, {
        mimeType: 'audio/webm;codecs=opus',
        audioBitsPerSecond: 16000
      });

      // Send audio chunks to server
      this.mediaRecorder.ondataavailable = (event) => {
        if (event.data.size > 0) {
          this.sendAudioChunk(event.data);
        }
      };

      // Start recording with 500ms chunks
      this.mediaRecorder.start(500);
      this.isRecording = true;

      console.debug('Audio streaming started');
      return { success: true };

    } catch (error) {
      console.error('Failed to start audio stream:', error);
      if (this.onError) {
        this.onError(error);
      }
      return { success: false, error };
    }
  }

  setupChannelHandlers() {
    this.channel.on("session_started", (payload) => {
      console.debug('Session started:', payload);
    });

    this.channel.on("transcription", (payload) => {
      console.debug('Transcription:', payload);
      if (this.onTranscription) {
        this.onTranscription(payload);
      }
    });

    this.channel.on("error", (payload) => {
      console.error('Channel error:', payload);
      if (this.onError) {
        this.onError(payload);
      }
    });
  }

  async sendAudioChunk(blob) {
    const arrayBuffer = await blob.arrayBuffer();
    const base64 = this.arrayBufferToBase64(arrayBuffer);
    
    this.channel.push("audio_chunk", { data: base64 })
      .receive("error", (error) => {
        console.error('Failed to send audio chunk:', error);
      });
  }

  arrayBufferToBase64(buffer) {
    let binary = '';
    const bytes = new Uint8Array(buffer);
    const len = bytes.byteLength;
    for (let i = 0; i < len; i++) {
      binary += String.fromCharCode(bytes[i]);
    }
    return window.btoa(binary);
  }

  async updateConfig(config) {
    return new Promise((resolve, reject) => {
      this.channel.push("config_update", config)
        .receive("ok", (resp) => resolve(resp))
        .receive("error", (resp) => reject(resp));
    });
  }

  async getStats() {
    return new Promise((resolve, reject) => {
      this.channel.push("get_stats", {})
        .receive("ok", (resp) => resolve(resp))
        .receive("error", (resp) => reject(resp));
    });
  }

  stop() {
    if (this.mediaRecorder && this.isRecording) {
      this.mediaRecorder.stop();
      this.isRecording = false;
    }

    if (this.stream) {
      this.stream.getTracks().forEach(track => track.stop());
      this.stream = null;
    }

    if (this.channel) {
      this.channel.leave();
      this.channel = null;
    }

    console.debug('Audio streaming stopped');
  }
}

export default AudioStream;