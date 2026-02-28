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
        console.debug('[Mirror] HTTP test successful:', data);
        return { success: true, data };
      } else {
        const error = await response.text();
        console.error('[Mirror] HTTP test failed:', error);
        return { success: false, error };
      }
    } catch (error) {
      console.error('[Mirror] HTTP test error:', error);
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
        console.debug('[Mirror] WebSocket joined:', resp);

        // Send test message
        channel.push('echo', {
          test: 'browser-test',
          timestamp: new Date().toISOString()
        });
      })
      .receive('error', resp => {
        console.error('[Mirror] WebSocket join failed:', resp);
      });

    channel.on('mirror', msg => {
      console.debug('[Mirror] WebSocket mirror received:', msg);
    });

    channel.on('heartbeat', msg => {
      console.debug('[Mirror] WebSocket heartbeat:', msg);
    });

    channel.on('dropped', msg => {
      console.warn('[Mirror] WebSocket message dropped:', msg);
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
      console.debug('[Mirror] SSE event received:', data);
    });

    eventSource.addEventListener('heartbeat', (e) => {
      const data = JSON.parse(e.data);
      console.debug('[Mirror] SSE heartbeat:', data);
    });

    eventSource.addEventListener('complete', (e) => {
      const data = JSON.parse(e.data);
      console.debug('[Mirror] SSE stream complete:', data);
      eventSource.close();
    });

    eventSource.addEventListener('error', (e) => {
      console.error('[Mirror] SSE error:', e);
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
