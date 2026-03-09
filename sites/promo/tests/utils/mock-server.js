/**
 * Mock Server Workers (MSW) Configuration
 *
 * Provides comprehensive API mocking for Chart.js integration tests.
 * Supports REST endpoints, WebSocket simulation, and SSE events.
 *
 * Created: 2026-03-09
 * Version: 1.0.0
 */

import { setupServer } from 'msw/node';
import { http, HttpResponse } from 'msw';

// Mock API responses storage
const mockResponses = {
  platformMetrics: null,
  revenueData: null,
  salesData: null,
  malformedData: null
};

// MSW handlers for API endpoints
const handlers = [
  // Platform metrics endpoint
  http.get('/api/v1/platform/metrics', () => {
    if (mockResponses.platformMetrics) {
      return HttpResponse.json(mockResponses.platformMetrics);
    }
    return HttpResponse.json({
      labels: ['Default'],
      datasets: [{ label: 'Default Data', data: [1] }]
    });
  }),

  // Analytics revenue endpoint
  http.get('/api/v1/analytics/revenue', () => {
    if (mockResponses.revenueData) {
      return HttpResponse.json(mockResponses.revenueData);
    }
    return HttpResponse.json({
      labels: ['Q1'],
      datasets: [{ label: 'Revenue', data: [100] }]
    });
  }),

  // Analytics sales endpoint
  http.get('/api/v1/analytics/sales', () => {
    if (mockResponses.salesData) {
      return HttpResponse.json(mockResponses.salesData);
    }
    return HttpResponse.json({
      labels: ['Product A'],
      datasets: [{ label: 'Sales', data: [10] }]
    });
  }),

  // Malformed data endpoint for testing error handling
  http.get('/api/v1/test/malformed', () => {
    if (mockResponses.malformedData) {
      return HttpResponse.json(mockResponses.malformedData);
    }
    return HttpResponse.json({ error: 'No malformed data set' });
  }),

  // Polling fallback endpoint
  http.get('/api/v1/platform/metrics', ({ request }) => {
    const url = new URL(request.url);
    const isPoll = url.searchParams.get('poll');

    if (isPoll) {
      return HttpResponse.json({ data: 'polling_fallback' });
    }

    return HttpResponse.json({
      labels: ['Default'],
      datasets: [{ label: 'Default Data', data: [1] }]
    });
  }),

  // Error simulation endpoints
  http.get('/api/v1/nonexistent/endpoint', () => {
    return HttpResponse.json(
      { error: 'Endpoint not found' },
      { status: 404 }
    );
  }),

  http.get('/api/v1/server/error', () => {
    return HttpResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }),

  // Health check endpoint
  http.get('/api/v1/health', () => {
    return HttpResponse.json({
      status: 'ok',
      timestamp: Date.now(),
      version: '1.0.0'
    });
  }),

  // Real-time data endpoints
  http.get('/api/v1/realtime/metrics', () => {
    return HttpResponse.json({
      type: 'realtime',
      data: {
        labels: ['Real-time'],
        datasets: [{ label: 'Live Data', data: [Math.random() * 100] }]
      }
    });
  }),

  // Authentication endpoints
  http.post('/api/v1/auth/login', () => {
    return HttpResponse.json({
      token: 'mock_jwt_token',
      expires: Date.now() + 3600000 // 1 hour
    });
  }),

  http.get('/api/v1/auth/verify', ({ request }) => {
    const authHeader = request.headers.get('Authorization');
    if (authHeader && authHeader.includes('Bearer mock_jwt_token')) {
      return HttpResponse.json({ valid: true, user: 'test_user' });
    }
    return HttpResponse.json({ valid: false }, { status: 401 });
  })
];

// Create MSW server instance
const server = setupServer(...handlers);

/**
 * Setup MSW server for tests
 */
export function setupMSW() {
  // Start server before all tests
  beforeAll(() => {
    server.listen({
      onUnhandledRequest: 'warn'
    });
  });

  // Reset handlers after each test
  afterEach(() => {
    server.resetHandlers();
    // Clear mock responses
    Object.keys(mockResponses).forEach(key => {
      mockResponses[key] = null;
    });
  });

  // Clean up after all tests
  afterAll(() => {
    server.close();
  });

  return server;
}

/**
 * Mock API response setters
 */
export const mockApiResponses = {
  platformMetrics: (data) => {
    mockResponses.platformMetrics = data;
  },

  revenueData: (data) => {
    mockResponses.revenueData = data;
  },

  salesData: (data) => {
    mockResponses.salesData = data;
  },

  malformedData: (data) => {
    mockResponses.malformedData = data;
  },

  // Dynamic response setter
  setResponse: (endpoint, data, status = 200) => {
    server.use(
      http.get(endpoint, () => {
        if (status !== 200) {
          return HttpResponse.json(data, { status });
        }
        return HttpResponse.json(data);
      })
    );
  },

  // Network error simulation
  simulateNetworkError: (endpoint) => {
    server.use(
      http.get(endpoint, () => {
        return HttpResponse.error();
      })
    );
  },

  // Timeout simulation
  simulateTimeout: (endpoint, delay = 5000) => {
    server.use(
      http.get(endpoint, async () => {
        await new Promise(resolve => setTimeout(resolve, delay));
        return HttpResponse.json({ timeout: true });
      })
    );
  },

  // Rate limiting simulation
  simulateRateLimit: (endpoint) => {
    server.use(
      http.get(endpoint, () => {
        return HttpResponse.json(
          { error: 'Rate limit exceeded' },
          {
            status: 429,
            headers: {
              'X-RateLimit-Limit': '100',
              'X-RateLimit-Remaining': '0',
              'X-RateLimit-Reset': (Date.now() + 60000).toString()
            }
          }
        );
      })
    );
  },

  // CORS error simulation
  simulateCORSError: (endpoint) => {
    server.use(
      http.get(endpoint, () => {
        return HttpResponse.json(
          { error: 'CORS policy violation' },
          {
            status: 403,
            headers: {
              'Access-Control-Allow-Origin': 'https://different-domain.com'
            }
          }
        );
      })
    );
  }
};

/**
 * WebSocket mock for real-time testing
 */
export function createMockWebSocketServer() {
  const mockClients = new Set();

  return {
    broadcast: (data) => {
      mockClients.forEach(client => {
        if (client.onmessage) {
          client.onmessage({ data: JSON.stringify(data) });
        }
      });
    },

    addClient: (client) => {
      mockClients.add(client);
    },

    removeClient: (client) => {
      mockClients.delete(client);
    },

    getClientCount: () => mockClients.size
  };
}

/**
 * Server-Sent Events mock
 */
export function createMockSSEServer() {
  const mockClients = new Set();

  return {
    sendEvent: (eventType, data) => {
      mockClients.forEach(client => {
        if (client.onmessage) {
          client.onmessage({
            type: eventType,
            data: JSON.stringify(data)
          });
        }
      });
    },

    addClient: (client) => {
      mockClients.add(client);
    },

    removeClient: (client) => {
      mockClients.delete(client);
    },

    getClientCount: () => mockClients.size
  };
}

/**
 * JSON-RPC 2.0 mock server
 */
export function setupMockJSONRPCServer() {
  const rpcMethods = new Map();

  // Add standard methods
  rpcMethods.set('chart.getData', async (params) => {
    return {
      labels: params.labels || ['Default'],
      datasets: params.datasets || [{ label: 'Default', data: [1] }]
    };
  });

  rpcMethods.set('chart.updateData', async (params) => {
    return { success: true, updated: params.data };
  });

  rpcMethods.set('system.health', async () => {
    return { status: 'healthy', timestamp: Date.now() };
  });

  server.use(
    http.post('/api/v1/jsonrpc', async ({ request }) => {
      const body = await request.json();

      // Validate JSON-RPC 2.0 format
      if (body.jsonrpc !== '2.0' || !body.method || !body.id) {
        return HttpResponse.json({
          jsonrpc: '2.0',
          error: { code: -32600, message: 'Invalid Request' },
          id: body.id || null
        });
      }

      // Execute method if it exists
      if (rpcMethods.has(body.method)) {
        try {
          const result = await rpcMethods.get(body.method)(body.params);
          return HttpResponse.json({
            jsonrpc: '2.0',
            result: result,
            id: body.id
          });
        } catch (error) {
          return HttpResponse.json({
            jsonrpc: '2.0',
            error: { code: -32603, message: 'Internal error', data: error.message },
            id: body.id
          });
        }
      } else {
        return HttpResponse.json({
          jsonrpc: '2.0',
          error: { code: -32601, message: 'Method not found' },
          id: body.id
        });
      }
    })
  );

  return {
    addMethod: (name, handler) => {
      rpcMethods.set(name, handler);
    },

    removeMethod: (name) => {
      rpcMethods.delete(name);
    },

    getMethods: () => Array.from(rpcMethods.keys())
  };
}

/**
 * Performance testing utilities
 */
export function createPerformanceMocks() {
  const metrics = {
    requests: [],
    responses: [],
    errors: []
  };

  // Override fetch to collect timing metrics
  const originalFetch = global.fetch;
  global.fetch = async (...args) => {
    const startTime = performance.now();

    try {
      const response = await originalFetch(...args);
      const endTime = performance.now();

      metrics.requests.push({
        url: args[0],
        startTime,
        endTime,
        duration: endTime - startTime,
        status: response.status,
        ok: response.ok
      });

      return response;
    } catch (error) {
      const endTime = performance.now();

      metrics.errors.push({
        url: args[0],
        startTime,
        endTime,
        duration: endTime - startTime,
        error: error.message
      });

      throw error;
    }
  };

  return {
    getMetrics: () => ({ ...metrics }),

    clearMetrics: () => {
      metrics.requests.length = 0;
      metrics.responses.length = 0;
      metrics.errors.length = 0;
    },

    getAverageResponseTime: () => {
      if (metrics.requests.length === 0) return 0;
      const total = metrics.requests.reduce((sum, req) => sum + req.duration, 0);
      return total / metrics.requests.length;
    },

    getErrorRate: () => {
      const total = metrics.requests.length + metrics.errors.length;
      if (total === 0) return 0;
      return metrics.errors.length / total;
    },

    restore: () => {
      global.fetch = originalFetch;
    }
  };
}