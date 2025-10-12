import { Socket } from "phoenix";
import { AudioStream } from "./audio_stream";

export const VoiceTestHook = {
  mounted() {
    this.audioStream = null;
    this.socket = new Socket("/socket", { params: { token: window.userToken } });
    this.socket.connect();

    // Handle start_audio_stream event from LiveView
    this.handleEvent("start_audio_stream", ({ user_id }) => {
      this.startAudioStream(user_id);
    });

    // Handle stop_audio_stream event from LiveView
    this.handleEvent("stop_audio_stream", () => {
      this.stopAudioStream();
    });
  },

  async startAudioStream(userId) {
    if (this.audioStream) {
      console.warn("Audio stream already active");
      return;
    }

    try {
      this.audioStream = new AudioStream(this.socket, userId);

      // Set up transcription callback
      this.audioStream.onTranscription = (transcription) => {
        this.pushEvent("transcription_received", transcription);
      };

      // Set up error callback
      this.audioStream.onError = (error) => {
        this.pushEvent("audio_error", { error: error.message || String(error) });
      };

      // Start streaming
      const result = await this.audioStream.start();

      if (!result.success) {
        this.pushEvent("audio_error", { error: result.error?.message || "Failed to start audio stream" });
      }

      // Poll for session stats every 5 seconds
      this.statsInterval = setInterval(async () => {
        if (this.audioStream) {
          try {
            const stats = await this.audioStream.getStats();
            this.pushEvent("session_stats", stats);
          } catch (error) {
            console.error("Failed to get session stats:", error);
          }
        }
      }, 5000);

    } catch (error) {
      console.error("Failed to start audio stream:", error);
      this.pushEvent("audio_error", { error: error.message || String(error) });
    }
  },

  stopAudioStream() {
    if (this.audioStream) {
      this.audioStream.stop();
      this.audioStream = null;
    }

    if (this.statsInterval) {
      clearInterval(this.statsInterval);
      this.statsInterval = null;
    }
  },

  destroyed() {
    this.stopAudioStream();
    if (this.socket) {
      this.socket.disconnect();
    }
  }
};

export default VoiceTestHook;