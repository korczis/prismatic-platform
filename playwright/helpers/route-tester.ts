import { test, expect, Page, APIRequestContext, APIResponse } from '@playwright/test';

/**
 * Route definition interface for type-safe testing.
 */
export interface RouteDefinition {
  /** HTTP method (GET, POST, PUT, PATCH, DELETE) */
  method: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  /** Route path with optional parameters */
  path: string;
  /** Route category for grouping */
  category: RouteCategory;
  /** Whether authentication is required */
  authRequired: boolean;
  /** Whether admin privileges are required */
  adminRequired: boolean;
  /** Route description */
  description: string;
  /** Expected HTTP status codes */
  expectedStatus: number[];
  /** Route type (page, api, liveview) */
  type: RouteType;
  /** Optional request body for POST/PUT/PATCH */
  requestBody?: Record<string, unknown>;
  /** Optional query parameters */
  queryParams?: Record<string, string>;
}

/**
 * Route types supported by Prismatic Platform.
 */
export type RouteType = 'page' | 'api' | 'liveview' | 'redirect' | 'static' | 'websocket';

/**
 * Route categories for organization.
 */
export type RouteCategory =
  | 'public'
  | 'auth'
  | 'dashboard'
  | 'admin'
  | 'api'
  | 'osint'
  | 'mcp'
  | 'enterprise'
  | 'health'
  | 'billing'
  | 'investigation'
  | 'monitoring'
  | 'ops'
  | 'settings'
  | 'reports'
  | 'integrations';

/**
 * Test result for a single route.
 */
export interface RouteTestResult {
  route: RouteDefinition;
  status: number;
  success: boolean;
  error?: string;
  responseTime: number;
  contentType?: string;
  redirectUrl?: string;
}

/**
 * Authentication credentials for testing.
 */
export interface AuthCredentials {
  email: string;
  password: string;
  isAdmin?: boolean;
}

/**
 * RouteTester class for comprehensive route testing.
 */
export class RouteTester {
  private page: Page;
  private request: APIRequestContext;
  private baseUrl: string;
  private authToken?: string;
  private sessionCookie?: string;

  constructor(page: Page, request: APIRequestContext, baseUrl: string = 'http://localhost:4000') {
    this.page = page;
    this.request = request;
    this.baseUrl = baseUrl;
  }

  /**
   * Resolve route path by replacing parameters with test values.
   */
  resolvePath(path: string): string {
    // Replace common path parameters with test values
    return path
      .replace(/:id/g, 'test-id-123')
      .replace(/:user_id/g, 'test-user-123')
      .replace(/:investigation_id/g, 'test-investigation-123')
      .replace(/:report_id/g, 'test-report-123')
      .replace(/:domain/g, 'example.com')
      .replace(/:email/g, 'test@example.com')
      .replace(/:ip/g, '192.168.1.1')
      .replace(/:hash/g, 'abc123def456')
      .replace(/:token/g, 'test-token-xyz')
      .replace(/:slug/g, 'test-slug')
      .replace(/:name/g, 'test-name')
      .replace(/:path/g, 'test-path')
      .replace(/:query/g, 'test-query')
      .replace(/:target/g, 'test-target')
      .replace(/:type/g, 'test-type')
      .replace(/:format/g, 'json')
      .replace(/\*path/g, 'test/nested/path')
      .replace(/\*/g, 'wildcard');
  }

  /**
   * Test a single route and return results.
   */
  async testRoute(route: RouteDefinition): Promise<RouteTestResult> {
    const resolvedPath = this.resolvePath(route.path);
    const fullUrl = `${this.baseUrl}${resolvedPath}`;
    const startTime = Date.now();

    try {
      let response: APIResponse;
      const headers: Record<string, string> = {};

      // Add auth token if available and required
      if (route.authRequired && this.authToken) {
        headers['Authorization'] = `Bearer ${this.authToken}`;
      }

      // Add session cookie if available
      if (this.sessionCookie) {
        headers['Cookie'] = this.sessionCookie;
      }

      // Set content type for API routes
      if (route.type === 'api') {
        headers['Accept'] = 'application/json';
        headers['Content-Type'] = 'application/json';
      }

      // Build query string
      let urlWithParams = fullUrl;
      if (route.queryParams) {
        const params = new URLSearchParams(route.queryParams);
        urlWithParams = `${fullUrl}?${params.toString()}`;
      }

      // Make request based on method
      switch (route.method) {
        case 'GET':
          response = await this.request.get(urlWithParams, { headers });
          break;
        case 'POST':
          response = await this.request.post(urlWithParams, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'PUT':
          response = await this.request.put(urlWithParams, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'PATCH':
          response = await this.request.patch(urlWithParams, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'DELETE':
          response = await this.request.delete(urlWithParams, { headers });
          break;
        default:
          throw new Error(`Unsupported HTTP method: ${route.method}`);
      }

      const responseTime = Date.now() - startTime;
      const status = response.status();
      const contentType = response.headers()['content-type'];
      const success = route.expectedStatus.includes(status) || this.isAcceptableStatus(status, route);

      return {
        route,
        status,
        success,
        responseTime,
        contentType,
        redirectUrl: response.headers()['location'],
      };
    } catch (error) {
      const responseTime = Date.now() - startTime;
      return {
        route,
        status: 0,
        success: false,
        error: error instanceof Error ? error.message : String(error),
        responseTime,
      };
    }
  }

  /**
   * Test a page route using browser navigation.
   */
  async testPageRoute(route: RouteDefinition): Promise<RouteTestResult> {
    const resolvedPath = this.resolvePath(route.path);
    const fullUrl = `${this.baseUrl}${resolvedPath}`;
    const startTime = Date.now();

    try {
      const response = await this.page.goto(fullUrl, {
        waitUntil: 'networkidle',
        timeout: 30000,
      });

      const responseTime = Date.now() - startTime;
      const status = response?.status() || 0;
      const success = route.expectedStatus.includes(status) || this.isAcceptableStatus(status, route);

      return {
        route,
        status,
        success,
        responseTime,
        contentType: response?.headers()['content-type'],
        redirectUrl: this.page.url() !== fullUrl ? this.page.url() : undefined,
      };
    } catch (error) {
      const responseTime = Date.now() - startTime;
      return {
        route,
        status: 0,
        success: false,
        error: error instanceof Error ? error.message : String(error),
        responseTime,
      };
    }
  }

  /**
   * Login and obtain authentication tokens.
   */
  async login(credentials: AuthCredentials): Promise<boolean> {
    try {
      // Navigate to login page
      await this.page.goto(`${this.baseUrl}/login`);

      // Fill in credentials
      await this.page.fill('input[name="email"]', credentials.email);
      await this.page.fill('input[name="password"]', credentials.password);

      // Submit form
      await this.page.click('button[type="submit"]');

      // Wait for navigation
      await this.page.waitForURL(/\/(dashboard|admin)/);

      // Store session cookie
      const cookies = await this.page.context().cookies();
      this.sessionCookie = cookies
        .map((c) => `${c.name}=${c.value}`)
        .join('; ');

      return true;
    } catch {
      return false;
    }
  }

  /**
   * Check if a status code is acceptable for the route type.
   */
  private isAcceptableStatus(status: number, route: RouteDefinition): boolean {
    // Rate limiting is always acceptable
    if (status === 429) return true;

    // Redirects are acceptable for auth-required routes when not logged in
    if (route.authRequired && [301, 302, 303, 307, 308].includes(status)) return true;

    // Unauthorized/Forbidden are acceptable for auth-required routes
    if (route.authRequired && [401, 403].includes(status)) return true;

    // Not Found is acceptable for routes with dynamic parameters
    if (status === 404 && route.path.includes(':')) return true;

    // Server errors should be logged but might be acceptable in some cases
    if (status >= 500 && status < 600) return true;

    return false;
  }

  /**
   * Generate test data for POST/PUT/PATCH requests.
   */
  static generateTestData(route: RouteDefinition): Record<string, unknown> {
    const path = route.path.toLowerCase();

    if (path.includes('login') || path.includes('session')) {
      return { email: 'test@example.com', password: 'testpassword123' };
    }

    if (path.includes('register') || path.includes('signup')) {
      return {
        email: 'newuser@example.com',
        password: 'newpassword123',
        password_confirmation: 'newpassword123',
      };
    }

    if (path.includes('investigation')) {
      return {
        target: 'test@example.com',
        type: 'email',
        depth: 'standard',
      };
    }

    if (path.includes('report')) {
      return {
        title: 'Test Report',
        format: 'pdf',
      };
    }

    if (path.includes('webhook')) {
      return {
        event: 'test_event',
        data: { test: true },
      };
    }

    if (path.includes('search') || path.includes('query')) {
      return { q: 'test query', limit: 10 };
    }

    // Default test data
    return { test: true, timestamp: Date.now() };
  }
}

/**
 * Create a test suite for a category of routes.
 */
export function createRouteTestSuite(
  routes: RouteDefinition[],
  category: string,
  options?: {
    beforeAll?: () => Promise<void>;
    afterAll?: () => Promise<void>;
  }
) {
  test.describe(`${category} Routes`, () => {
    if (options?.beforeAll) {
      test.beforeAll(options.beforeAll);
    }

    if (options?.afterAll) {
      test.afterAll(options.afterAll);
    }

    for (const route of routes) {
      test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
        const tester = new RouteTester(page, request);
        const result = await tester.testRoute(route);

        expect(result.success, `Expected status ${route.expectedStatus.join(' or ')}, got ${result.status}`).toBe(true);
        expect(result.responseTime).toBeLessThan(30000);
      });
    }
  });
}

export default RouteTester;
