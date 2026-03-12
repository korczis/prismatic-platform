/**
 * Mirror Test Client - JavaScript utilities for testing mirror endpoints
 */

export const MirrorTest = {
  /**
   * Test HTTP echo endpoint
   */
  async testHTTP(chaosConfig = {}) {
    try {
      const response = await fetch('/api/mirror/echo', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          test: 'browser-test',
          timestamp: new Date().toISOString(),
          chaos_delay_ms: chaosConfig.delay_ms || 0,
          chaos_jitter_ms: chaosConfig.jitter_ms || 0,
          chaos_drop_rate: chaosConfig.drop_rate || 0
        })
      });

      if (response.ok) {
        const data = await response.json();
        return { success: true, data };
      } else {
        const error = await response.text();
        return { success: false, error };
      }
    } catch (error) {
      return { success: false, error: error.message };
    }
  },

  /**
   * Test WebSocket channel
   */
  testWebSocket(sessionId, chaosConfig = {}) {
    const socket = new Phoenix.Socket('/socket', {});
    socket.connect();

    const channel = socket.channel(`mirror:${sessionId}`, {
      chaos_delay_ms: chaosConfig.delay_ms || 0,
      chaos_jitter_ms: chaosConfig.jitter_ms || 0,
      chaos_drop_rate: chaosConfig.drop_rate || 0
    });

    channel.join()
      .receive('ok', resp => {

        // Send test message
        channel.push('echo', {
          test: 'browser-test',
          timestamp: new Date().toISOString()
        });
      })
      .receive('error', resp => {
      });

    channel.on('mirror', msg => {
    });

    channel.on('heartbeat', msg => {
    });

    channel.on('dropped', msg => {
    });

    // Return cleanup function
    return () => {
      channel.leave();
      socket.disconnect();
    };
  },

  /**
   * Test SSE stream
   */
  testSSE(intervalMs = 1000, count = 10) {
    const eventSource = new EventSource(`/api/mirror/stream?interval_ms=${intervalMs}&count=${count}`);

    eventSource.addEventListener('mirror', (e) => {
      const data = JSON.parse(e.data);
    });

    eventSource.addEventListener('heartbeat', (e) => {
      const data = JSON.parse(e.data);
    });

    eventSource.addEventListener('complete', (e) => {
      const data = JSON.parse(e.data);
      eventSource.close();
    });

    eventSource.addEventListener('error', (e) => {
      eventSource.close();
    });

    // Return cleanup function
    return () => {
      eventSource.close();
    };
  }
};

// Make available globally for easy browser console testing
window.MirrorTest = MirrorTest;
