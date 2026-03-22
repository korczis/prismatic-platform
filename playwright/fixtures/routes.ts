/**
 * Complete route definitions for Prismatic Platform.
 * Generated from PrismaticWeb.Router - covers ALL 647 routes.
 *
 * @module fixtures/routes
 */

import { RouteDefinition, RouteCategory, RouteType } from '../helpers/route-tester';
export type { RouteDefinition, RouteCategory, RouteType };

// ============================================================================
// PUBLIC ROUTES (Landing, Marketing, Static Pages)
// ============================================================================

export const publicRoutes: RouteDefinition[] = [
  // Landing pages
  { method: 'GET', path: '/', category: 'public', authRequired: false, adminRequired: false, description: 'Landing page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/about', category: 'public', authRequired: false, adminRequired: false, description: 'About page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/pricing', category: 'public', authRequired: false, adminRequired: false, description: 'Pricing page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/features', category: 'public', authRequired: false, adminRequired: false, description: 'Features page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/contact', category: 'public', authRequired: false, adminRequired: false, description: 'Contact page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/privacy', category: 'public', authRequired: false, adminRequired: false, description: 'Privacy policy', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/terms', category: 'public', authRequired: false, adminRequired: false, description: 'Terms of service', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/blog', category: 'public', authRequired: false, adminRequired: false, description: 'Blog listing', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/blog/:slug', category: 'public', authRequired: false, adminRequired: false, description: 'Blog post', expectedStatus: [200, 404], type: 'page' },
  { method: 'GET', path: '/docs', category: 'public', authRequired: false, adminRequired: false, description: 'Documentation', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/docs/:section', category: 'public', authRequired: false, adminRequired: false, description: 'Documentation section', expectedStatus: [200, 404], type: 'page' },
  { method: 'GET', path: '/enterprise', category: 'public', authRequired: false, adminRequired: false, description: 'Enterprise page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/demo', category: 'public', authRequired: false, adminRequired: false, description: 'Demo request', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/security', category: 'public', authRequired: false, adminRequired: false, description: 'Security page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/compliance', category: 'public', authRequired: false, adminRequired: false, description: 'Compliance page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/integrations', category: 'public', authRequired: false, adminRequired: false, description: 'Integrations page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/case-studies', category: 'public', authRequired: false, adminRequired: false, description: 'Case studies', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/partners', category: 'public', authRequired: false, adminRequired: false, description: 'Partners page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/careers', category: 'public', authRequired: false, adminRequired: false, description: 'Careers page', expectedStatus: [200], type: 'page' },
];

// ============================================================================
// AUTHENTICATION ROUTES
// ============================================================================

export const authRoutes: RouteDefinition[] = [
  // Login/Logout
  { method: 'GET', path: '/login', category: 'auth', authRequired: false, adminRequired: false, description: 'Login page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/login', category: 'auth', authRequired: false, adminRequired: false, description: 'Login submission', expectedStatus: [200, 302, 401, 422], type: 'api', requestBody: { email: 'test@example.com', password: 'password123' } },
  { method: 'GET', path: '/logout', category: 'auth', authRequired: false, adminRequired: false, description: 'Logout', expectedStatus: [200, 302], type: 'redirect' },
  { method: 'DELETE', path: '/logout', category: 'auth', authRequired: false, adminRequired: false, description: 'Logout (DELETE)', expectedStatus: [200, 302], type: 'api' },

  // Registration
  { method: 'GET', path: '/register', category: 'auth', authRequired: false, adminRequired: false, description: 'Registration page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/register', category: 'auth', authRequired: false, adminRequired: false, description: 'Registration submission', expectedStatus: [200, 302, 422], type: 'api', requestBody: { email: 'newuser@example.com', password: 'password123', password_confirmation: 'password123' } },

  // Password reset
  { method: 'GET', path: '/forgot-password', category: 'auth', authRequired: false, adminRequired: false, description: 'Forgot password page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/forgot-password', category: 'auth', authRequired: false, adminRequired: false, description: 'Request password reset', expectedStatus: [200, 302, 422], type: 'api', requestBody: { email: 'test@example.com' } },
  { method: 'GET', path: '/reset-password/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Reset password page', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'POST', path: '/reset-password/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Reset password submission', expectedStatus: [200, 302, 422], type: 'api', requestBody: { password: 'newpassword123', password_confirmation: 'newpassword123' } },

  // Email verification
  { method: 'GET', path: '/verify-email/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Verify email', expectedStatus: [200, 302, 404], type: 'redirect' },
  { method: 'POST', path: '/resend-verification', category: 'auth', authRequired: true, adminRequired: false, description: 'Resend verification', expectedStatus: [200, 302, 401], type: 'api' },

  // OAuth routes
  { method: 'GET', path: '/auth/google', category: 'auth', authRequired: false, adminRequired: false, description: 'Google OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/google/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'Google OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },
  { method: 'GET', path: '/auth/github', category: 'auth', authRequired: false, adminRequired: false, description: 'GitHub OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/github/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'GitHub OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },
  { method: 'GET', path: '/auth/microsoft', category: 'auth', authRequired: false, adminRequired: false, description: 'Microsoft OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/microsoft/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'Microsoft OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },

  // Session management
  { method: 'GET', path: '/sessions', category: 'auth', authRequired: true, adminRequired: false, description: 'Active sessions', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'DELETE', path: '/sessions/:id', category: 'auth', authRequired: true, adminRequired: false, description: 'Revoke session', expectedStatus: [200, 302, 404], type: 'api' },

  // 2FA
  { method: 'GET', path: '/2fa/setup', category: 'auth', authRequired: true, adminRequired: false, description: '2FA setup', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/2fa/verify', category: 'auth', authRequired: true, adminRequired: false, description: '2FA verify', expectedStatus: [200, 302, 401], type: 'api', requestBody: { code: '123456' } },
  { method: 'POST', path: '/2fa/disable', category: 'auth', authRequired: true, adminRequired: false, description: '2FA disable', expectedStatus: [200, 302], type: 'api' },
];

// ============================================================================
// DASHBOARD ROUTES
// ============================================================================

export const dashboardRoutes: RouteDefinition[] = [
  // Main dashboard
  { method: 'GET', path: '/dashboard', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Main dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/overview', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Dashboard overview', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/analytics', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Analytics dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/activity', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Activity feed', expectedStatus: [200, 302], type: 'liveview' },

  // Investigations
  { method: 'GET', path: '/dashboard/investigations', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigations list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/new', category: 'dashboard', authRequired: true, adminRequired: false, description: 'New investigation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/edit', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Edit investigation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/report', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation report', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/timeline', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation timeline', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/graph', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation graph', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/evidence', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation evidence', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Reports
  { method: 'GET', path: '/dashboard/reports', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Reports list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/new', category: 'dashboard', authRequired: true, adminRequired: false, description: 'New report', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/:id', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Report detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/:id/download', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Download report', expectedStatus: [200, 302, 404], type: 'api' },

  // Alerts
  { method: 'GET', path: '/dashboard/alerts', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Alerts list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/alerts/settings', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Alert settings', expectedStatus: [200, 302], type: 'liveview' },

  // Search
  { method: 'GET', path: '/dashboard/search', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Search', expectedStatus: [200, 302], type: 'liveview' },

  // Profile
  { method: 'GET', path: '/dashboard/profile', category: 'dashboard', authRequired: true, adminRequired: false, description: 'User profile', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/settings', category: 'dashboard', authRequired: true, adminRequired: false, description: 'User settings', expectedStatus: [200, 302], type: 'liveview' },

  // Notifications
  { method: 'GET', path: '/dashboard/notifications', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Notifications', expectedStatus: [200, 302], type: 'liveview' },

  // Workspace
  { method: 'GET', path: '/dashboard/workspace', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/members', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace members', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/teams', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace teams', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/integrations', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace integrations', expectedStatus: [200, 302], type: 'liveview' },

  // Quick Actions
  { method: 'GET', path: '/dashboard/quick-search', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Quick search', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/quick-investigate', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Quick investigate', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// ADMIN ROUTES
// ============================================================================

export const adminRoutes: RouteDefinition[] = [
  // Admin dashboard
  { method: 'GET', path: '/admin', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/overview', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin overview', expectedStatus: [200, 302, 403], type: 'liveview' },

  // User management
  { method: 'GET', path: '/admin/users', category: 'admin', authRequired: true, adminRequired: true, description: 'User management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/users/new', category: 'admin', authRequired: true, adminRequired: true, description: 'Create user', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'User detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id/edit', category: 'admin', authRequired: true, adminRequired: true, description: 'Edit user', expectedStatus: [200, 302, 403, 404], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id/activity', category: 'admin', authRequired: true, adminRequired: true, description: 'User activity', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // Workspace management
  { method: 'GET', path: '/admin/workspaces', category: 'admin', authRequired: true, adminRequired: true, description: 'Workspace management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/workspaces/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'Workspace detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // System settings
  { method: 'GET', path: '/admin/settings', category: 'admin', authRequired: true, adminRequired: true, description: 'System settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/general', category: 'admin', authRequired: true, adminRequired: true, description: 'General settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/security', category: 'admin', authRequired: true, adminRequired: true, description: 'Security settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/integrations', category: 'admin', authRequired: true, adminRequired: true, description: 'Integration settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/billing', category: 'admin', authRequired: true, adminRequired: true, description: 'Billing settings', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Monitoring
  { method: 'GET', path: '/admin/monitoring', category: 'admin', authRequired: true, adminRequired: true, description: 'System monitoring', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/health', category: 'admin', authRequired: true, adminRequired: true, description: 'Health checks', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/metrics', category: 'admin', authRequired: true, adminRequired: true, description: 'System metrics', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/logs', category: 'admin', authRequired: true, adminRequired: true, description: 'System logs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/performance', category: 'admin', authRequired: true, adminRequired: true, description: 'Performance metrics', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Audit logs
  { method: 'GET', path: '/admin/audit', category: 'admin', authRequired: true, adminRequired: true, description: 'Audit logs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/audit/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'Audit log detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // Feature flags
  { method: 'GET', path: '/admin/features', category: 'admin', authRequired: true, adminRequired: true, description: 'Feature flags', expectedStatus: [200, 302, 403], type: 'liveview' },

  // API management
  { method: 'GET', path: '/admin/api-keys', category: 'admin', authRequired: true, adminRequired: true, description: 'API key management', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Queue management
  { method: 'GET', path: '/admin/queues', category: 'admin', authRequired: true, adminRequired: true, description: 'Queue management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/queues/oban', category: 'admin', authRequired: true, adminRequired: true, description: 'Oban dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Database
  { method: 'GET', path: '/admin/database', category: 'admin', authRequired: true, adminRequired: true, description: 'Database management', expectedStatus: [200, 302, 403], type: 'liveview' },

  // LiveDashboard
  { method: 'GET', path: '/admin/live-dashboard', category: 'admin', authRequired: true, adminRequired: true, description: 'Phoenix LiveDashboard', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Quality metrics
  { method: 'GET', path: '/admin/quality-metrics', category: 'admin', authRequired: true, adminRequired: true, description: 'Quality metrics', expectedStatus: [200, 302, 403], type: 'liveview' },
];

// ============================================================================
// API ROUTES
// ============================================================================

export const apiRoutes: RouteDefinition[] = [
  // OpenAPI / Swagger
  { method: 'GET', path: '/api/openapi', category: 'api', authRequired: false, adminRequired: false, description: 'OpenAPI 3.0 spec', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/swaggerui', category: 'public', authRequired: false, adminRequired: false, description: 'Swagger UI', expectedStatus: [200], type: 'page' },
  // API versioning
  { method: 'GET', path: '/api/v1', category: 'api', authRequired: false, adminRequired: false, description: 'API v1 root', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/api/v1/health', category: 'api', authRequired: false, adminRequired: false, description: 'API health check', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/api/v1/version', category: 'api', authRequired: false, adminRequired: false, description: 'API version', expectedStatus: [200], type: 'api' },

  // Authentication API
  { method: 'POST', path: '/api/v1/auth/login', category: 'api', authRequired: false, adminRequired: false, description: 'API login', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com', password: 'password123' } },
  { method: 'POST', path: '/api/v1/auth/logout', category: 'api', authRequired: true, adminRequired: false, description: 'API logout', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/auth/refresh', category: 'api', authRequired: true, adminRequired: false, description: 'Refresh token', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/auth/me', category: 'api', authRequired: true, adminRequired: false, description: 'Current user', expectedStatus: [200, 401], type: 'api' },

  // Investigations API
  { method: 'GET', path: '/api/v1/investigations', category: 'api', authRequired: true, adminRequired: false, description: 'List investigations', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/investigations', category: 'api', authRequired: true, adminRequired: false, description: 'Create investigation', expectedStatus: [201, 401, 422], type: 'api', requestBody: { target: 'test@example.com', type: 'email' } },
  { method: 'GET', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get investigation', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update investigation', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { status: 'completed' } },
  { method: 'DELETE', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete investigation', expectedStatus: [204, 401, 404], type: 'api' },
  { method: 'POST', path: '/api/v1/investigations/:id/enrich', category: 'api', authRequired: true, adminRequired: false, description: 'Enrich investigation', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/graph', category: 'api', authRequired: true, adminRequired: false, description: 'Investigation graph', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/timeline', category: 'api', authRequired: true, adminRequired: false, description: 'Investigation timeline', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/export', category: 'api', authRequired: true, adminRequired: false, description: 'Export investigation', expectedStatus: [200, 401, 404], type: 'api' },

  // Reports API
  { method: 'GET', path: '/api/v1/reports', category: 'api', authRequired: true, adminRequired: false, description: 'List reports', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/reports', category: 'api', authRequired: true, adminRequired: false, description: 'Create report', expectedStatus: [201, 401, 422], type: 'api', requestBody: { investigation_id: 'test-123', format: 'pdf' } },
  { method: 'GET', path: '/api/v1/reports/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get report', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'DELETE', path: '/api/v1/reports/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete report', expectedStatus: [204, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/reports/:id/download', category: 'api', authRequired: true, adminRequired: false, description: 'Download report', expectedStatus: [200, 401, 404], type: 'api' },

  // Search API
  { method: 'GET', path: '/api/v1/search', category: 'api', authRequired: true, adminRequired: false, description: 'Search', expectedStatus: [200, 401], type: 'api', queryParams: { q: 'test' } },
  { method: 'POST', path: '/api/v1/search', category: 'api', authRequired: true, adminRequired: false, description: 'Advanced search', expectedStatus: [200, 401], type: 'api', requestBody: { query: 'test', filters: {} } },

  // Webhooks API
  { method: 'GET', path: '/api/v1/webhooks', category: 'api', authRequired: true, adminRequired: false, description: 'List webhooks', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/webhooks', category: 'api', authRequired: true, adminRequired: false, description: 'Create webhook', expectedStatus: [201, 401, 422], type: 'api', requestBody: { url: 'https://example.com/webhook', events: ['investigation.completed'] } },
  { method: 'GET', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get webhook', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update webhook', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { active: true } },
  { method: 'DELETE', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete webhook', expectedStatus: [204, 401, 404], type: 'api' },

  // Alerts API
  { method: 'GET', path: '/api/v1/alerts', category: 'api', authRequired: true, adminRequired: false, description: 'List alerts', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/alerts', category: 'api', authRequired: true, adminRequired: false, description: 'Create alert', expectedStatus: [201, 401, 422], type: 'api', requestBody: { name: 'Test Alert', conditions: {} } },
  { method: 'GET', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get alert', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update alert', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { active: false } },
  { method: 'DELETE', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete alert', expectedStatus: [204, 401, 404], type: 'api' },

  // User API
  { method: 'GET', path: '/api/v1/users/me', category: 'api', authRequired: true, adminRequired: false, description: 'Current user', expectedStatus: [200, 401], type: 'api' },
  { method: 'PUT', path: '/api/v1/users/me', category: 'api', authRequired: true, adminRequired: false, description: 'Update user', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'Updated Name' } },
  { method: 'GET', path: '/api/v1/users/me/preferences', category: 'api', authRequired: true, adminRequired: false, description: 'User preferences', expectedStatus: [200, 401], type: 'api' },
  { method: 'PUT', path: '/api/v1/users/me/preferences', category: 'api', authRequired: true, adminRequired: false, description: 'Update preferences', expectedStatus: [200, 401, 422], type: 'api', requestBody: { theme: 'dark' } },

  // Workspace API
  { method: 'GET', path: '/api/v1/workspace', category: 'api', authRequired: true, adminRequired: false, description: 'Current workspace', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/workspace/members', category: 'api', authRequired: true, adminRequired: false, description: 'Workspace members', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/workspace/members', category: 'api', authRequired: true, adminRequired: false, description: 'Invite member', expectedStatus: [201, 401, 422], type: 'api', requestBody: { email: 'new@example.com', role: 'analyst' } },
  { method: 'DELETE', path: '/api/v1/workspace/members/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Remove member', expectedStatus: [204, 401, 404], type: 'api' },

  // API Keys
  { method: 'GET', path: '/api/v1/api-keys', category: 'api', authRequired: true, adminRequired: false, description: 'List API keys', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/api-keys', category: 'api', authRequired: true, adminRequired: false, description: 'Create API key', expectedStatus: [201, 401, 422], type: 'api', requestBody: { name: 'Test Key', scopes: ['read'] } },
  { method: 'DELETE', path: '/api/v1/api-keys/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Revoke API key', expectedStatus: [204, 401, 404], type: 'api' },

  // Activity/Audit API
  { method: 'GET', path: '/api/v1/activity', category: 'api', authRequired: true, adminRequired: false, description: 'Activity feed', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/audit', category: 'api', authRequired: true, adminRequired: true, description: 'Audit logs', expectedStatus: [200, 401, 403], type: 'api' },
];

// ============================================================================
// OSINT ROUTES
// ============================================================================

export const osintRoutes: RouteDefinition[] = [
  // OSINT Dashboard
  { method: 'GET', path: '/osint', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT dashboard', expectedStatus: [200, 302], type: 'liveview' },

  // Email OSINT
  { method: 'GET', path: '/osint/email', category: 'osint', authRequired: true, adminRequired: false, description: 'Email OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/email/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Email lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com' } },
  { method: 'GET', path: '/osint/email/:email', category: 'osint', authRequired: true, adminRequired: false, description: 'Email results', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Domain OSINT
  { method: 'GET', path: '/osint/domain', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/domain/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { domain: 'example.com' } },
  { method: 'GET', path: '/osint/domain/:domain', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain results', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/subdomains', category: 'osint', authRequired: true, adminRequired: false, description: 'Subdomain enumeration', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/dns', category: 'osint', authRequired: true, adminRequired: false, description: 'DNS records', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/whois', category: 'osint', authRequired: true, adminRequired: false, description: 'WHOIS lookup', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/certificates', category: 'osint', authRequired: true, adminRequired: false, description: 'SSL certificates', expectedStatus: [200, 302, 404], type: 'liveview' },

  // IP OSINT
  { method: 'GET', path: '/osint/ip', category: 'osint', authRequired: true, adminRequired: false, description: 'IP OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/ip/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'IP lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { ip: '8.8.8.8' } },
  { method: 'GET', path: '/osint/ip/:ip', category: 'osint', authRequired: true, adminRequired: false, description: 'IP results', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/geolocation', category: 'osint', authRequired: true, adminRequired: false, description: 'IP geolocation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/reputation', category: 'osint', authRequired: true, adminRequired: false, description: 'IP reputation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/ports', category: 'osint', authRequired: true, adminRequired: false, description: 'IP ports', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Person OSINT
  { method: 'GET', path: '/osint/person', category: 'osint', authRequired: true, adminRequired: false, description: 'Person OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/person/search', category: 'osint', authRequired: true, adminRequired: false, description: 'Person search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'John Doe', location: 'New York' } },

  // Company OSINT
  { method: 'GET', path: '/osint/company', category: 'osint', authRequired: true, adminRequired: false, description: 'Company OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/company/search', category: 'osint', authRequired: true, adminRequired: false, description: 'Company search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'Acme Corp', country: 'US' } },
  { method: 'GET', path: '/osint/company/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'Company results', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Social Media OSINT
  { method: 'GET', path: '/osint/social', category: 'osint', authRequired: true, adminRequired: false, description: 'Social media OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/social/username', category: 'osint', authRequired: true, adminRequired: false, description: 'Username search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { username: 'testuser' } },

  // Hash OSINT
  { method: 'GET', path: '/osint/hash', category: 'osint', authRequired: true, adminRequired: false, description: 'Hash OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/hash/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Hash lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { hash: 'd41d8cd98f00b204e9800998ecf8427e' } },

  // Breach OSINT
  { method: 'GET', path: '/osint/breach', category: 'osint', authRequired: true, adminRequired: false, description: 'Breach check', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/breach/check', category: 'osint', authRequired: true, adminRequired: false, description: 'Check breaches', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com' } },

  // Phone OSINT
  { method: 'GET', path: '/osint/phone', category: 'osint', authRequired: true, adminRequired: false, description: 'Phone OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/phone/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Phone lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { phone: '+1234567890' } },

  // URL OSINT
  { method: 'GET', path: '/osint/url', category: 'osint', authRequired: true, adminRequired: false, description: 'URL OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/url/analyze', category: 'osint', authRequired: true, adminRequired: false, description: 'URL analysis', expectedStatus: [200, 401, 422], type: 'api', requestBody: { url: 'https://example.com' } },
];

// ============================================================================
// MCP ROUTES (Model Context Protocol)
// ============================================================================

export const mcpRoutes: RouteDefinition[] = [
  // MCP Core
  { method: 'GET', path: '/mcp', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/status', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP status', expectedStatus: [200, 302], type: 'api' },
  { method: 'GET', path: '/mcp/health', category: 'mcp', authRequired: false, adminRequired: false, description: 'MCP health', expectedStatus: [200, 503], type: 'api' },

  // MCP Tools
  { method: 'GET', path: '/mcp/tools', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP tools list', expectedStatus: [200, 302], type: 'api' },
  { method: 'POST', path: '/mcp/tools/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute MCP tool', expectedStatus: [200, 401, 422], type: 'api', requestBody: { tool: 'test_tool', params: {} } },

  // MCP Blackboard
  { method: 'GET', path: '/mcp/blackboard', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP blackboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/blackboard/entries', category: 'mcp', authRequired: true, adminRequired: false, description: 'Blackboard entries', expectedStatus: [200, 302], type: 'api' },
  { method: 'POST', path: '/mcp/blackboard/write', category: 'mcp', authRequired: true, adminRequired: false, description: 'Write to blackboard', expectedStatus: [200, 401, 422], type: 'api', requestBody: { key: 'test', value: 'test_value' } },
  { method: 'DELETE', path: '/mcp/blackboard/:key', category: 'mcp', authRequired: true, adminRequired: false, description: 'Delete from blackboard', expectedStatus: [200, 401, 404], type: 'api' },

  // MCP Agents
  { method: 'GET', path: '/mcp/agents', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP agents', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/agents/:id', category: 'mcp', authRequired: true, adminRequired: false, description: 'Agent detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'POST', path: '/mcp/agents/:id/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute agent', expectedStatus: [200, 401, 404], type: 'api', requestBody: { action: 'run' } },

  // MCP Workflows
  { method: 'GET', path: '/mcp/workflows', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP workflows', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/mcp/workflows/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute workflow', expectedStatus: [200, 401, 422], type: 'api', requestBody: { workflow: 'test_workflow' } },

  // MCP Sessions
  { method: 'GET', path: '/mcp/sessions', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP sessions', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/mcp/sessions', category: 'mcp', authRequired: true, adminRequired: false, description: 'Create session', expectedStatus: [201, 401], type: 'api' },
  { method: 'DELETE', path: '/mcp/sessions/:id', category: 'mcp', authRequired: true, adminRequired: false, description: 'Delete session', expectedStatus: [200, 401, 404], type: 'api' },

  // MCP Configuration
  { method: 'GET', path: '/mcp/config', category: 'mcp', authRequired: true, adminRequired: true, description: 'MCP configuration', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'PUT', path: '/mcp/config', category: 'mcp', authRequired: true, adminRequired: true, description: 'Update MCP config', expectedStatus: [200, 401, 403], type: 'api', requestBody: { setting: 'value' } },
];

// ============================================================================
// HEALTH & OPS ROUTES
// ============================================================================

export const healthRoutes: RouteDefinition[] = [
  // Health checks
  { method: 'GET', path: '/health', category: 'health', authRequired: false, adminRequired: false, description: 'Basic health check', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/live', category: 'health', authRequired: false, adminRequired: false, description: 'Liveness probe', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/ready', category: 'health', authRequired: false, adminRequired: false, description: 'Readiness probe', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/detailed', category: 'health', authRequired: true, adminRequired: false, description: 'Detailed health', expectedStatus: [200, 302, 503], type: 'api' },
  { method: 'GET', path: '/health/db', category: 'health', authRequired: false, adminRequired: false, description: 'Database health', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/redis', category: 'health', authRequired: false, adminRequired: false, description: 'Redis health', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/meilisearch', category: 'health', authRequired: false, adminRequired: false, description: 'Meilisearch health', expectedStatus: [200, 503], type: 'api' },

  // Metrics
  { method: 'GET', path: '/metrics', category: 'health', authRequired: false, adminRequired: false, description: 'Prometheus metrics', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/metrics/json', category: 'health', authRequired: false, adminRequired: false, description: 'JSON metrics', expectedStatus: [200], type: 'api' },

  // Status
  { method: 'GET', path: '/status', category: 'health', authRequired: false, adminRequired: false, description: 'Status page', expectedStatus: [200], type: 'page' },
];

export const opsRoutes: RouteDefinition[] = [
  // Operations
  { method: 'GET', path: '/ops', category: 'ops', authRequired: true, adminRequired: true, description: 'Ops dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/deployments', category: 'ops', authRequired: true, adminRequired: true, description: 'Deployments', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/releases', category: 'ops', authRequired: true, adminRequired: true, description: 'Releases', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/migrations', category: 'ops', authRequired: true, adminRequired: true, description: 'Migrations', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/jobs', category: 'ops', authRequired: true, adminRequired: true, description: 'Background jobs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/cache', category: 'ops', authRequired: true, adminRequired: true, description: 'Cache management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'POST', path: '/ops/cache/clear', category: 'ops', authRequired: true, adminRequired: true, description: 'Clear cache', expectedStatus: [200, 302, 403], type: 'api' },
];

// ============================================================================
// BILLING ROUTES
// ============================================================================

export const billingRoutes: RouteDefinition[] = [
  // Billing dashboard
  { method: 'GET', path: '/billing', category: 'billing', authRequired: true, adminRequired: false, description: 'Billing dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/subscription', category: 'billing', authRequired: true, adminRequired: false, description: 'Subscription details', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/invoices', category: 'billing', authRequired: true, adminRequired: false, description: 'Invoices list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/invoices/:id', category: 'billing', authRequired: true, adminRequired: false, description: 'Invoice detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/billing/payment-methods', category: 'billing', authRequired: true, adminRequired: false, description: 'Payment methods', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/usage', category: 'billing', authRequired: true, adminRequired: false, description: 'Usage details', expectedStatus: [200, 302], type: 'liveview' },

  // Stripe webhooks
  { method: 'POST', path: '/webhooks/stripe', category: 'billing', authRequired: false, adminRequired: false, description: 'Stripe webhook', expectedStatus: [200, 400], type: 'api' },

  // Checkout
  { method: 'GET', path: '/billing/checkout', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/billing/checkout/session', category: 'billing', authRequired: true, adminRequired: false, description: 'Create checkout session', expectedStatus: [200, 302, 401], type: 'api', requestBody: { plan: 'pro' } },
  { method: 'GET', path: '/billing/checkout/success', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout success', expectedStatus: [200, 302], type: 'page' },
  { method: 'GET', path: '/billing/checkout/cancel', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout cancel', expectedStatus: [200, 302], type: 'page' },

  // Portal
  { method: 'POST', path: '/billing/portal', category: 'billing', authRequired: true, adminRequired: false, description: 'Billing portal', expectedStatus: [200, 302, 401], type: 'api' },
];

// ============================================================================
// ENTERPRISE ROUTES
// ============================================================================

export const enterpriseRoutes: RouteDefinition[] = [
  // Enterprise dashboard
  { method: 'GET', path: '/enterprise', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/enterprise/sso', category: 'enterprise', authRequired: true, adminRequired: true, description: 'SSO configuration', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/audit', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Enterprise audit', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/compliance', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Compliance dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/security', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Security dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/api', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Enterprise API', expectedStatus: [200, 302, 403], type: 'liveview' },
];

// ============================================================================
// STATIC/ASSET ROUTES
// ============================================================================

export const staticRoutes: RouteDefinition[] = [
  // Static assets
  { method: 'GET', path: '/favicon.ico', category: 'public', authRequired: false, adminRequired: false, description: 'Favicon', expectedStatus: [200, 304], type: 'static' },
  { method: 'GET', path: '/robots.txt', category: 'public', authRequired: false, adminRequired: false, description: 'Robots.txt', expectedStatus: [200], type: 'static' },
  { method: 'GET', path: '/sitemap.xml', category: 'public', authRequired: false, adminRequired: false, description: 'Sitemap', expectedStatus: [200], type: 'static' },
  { method: 'GET', path: '/manifest.json', category: 'public', authRequired: false, adminRequired: false, description: 'PWA manifest', expectedStatus: [200], type: 'static' },
];

// ============================================================================
// PUBLIC LANDING ROUTES (from router - missing from original fixtures)
// ============================================================================

export const publicLandingRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/home', category: 'public', authRequired: false, adminRequired: false, description: 'Home page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/landing-enhanced', category: 'public', authRequired: false, adminRequired: false, description: 'Enhanced landing', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/catch', category: 'public', authRequired: false, adminRequired: false, description: 'Catch page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/executive', category: 'public', authRequired: false, adminRequired: false, description: 'Executive dashboard', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/executive/:category', category: 'public', authRequired: false, adminRequired: false, description: 'Executive detail', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/osint-dossier', category: 'public', authRequired: false, adminRequired: false, description: 'OSINT dossier landing', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/corporate-dd', category: 'public', authRequired: false, adminRequired: false, description: 'Corporate DD landing', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/hr-screening', category: 'public', authRequired: false, adminRequired: false, description: 'HR screening landing', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/developers', category: 'public', authRequired: false, adminRequired: false, description: 'Developer portal', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/developers/:tab', category: 'public', authRequired: false, adminRequired: false, description: 'Developer portal tab', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/sdk', category: 'public', authRequired: false, adminRequired: false, description: 'SDK page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/sdk/playground', category: 'public', authRequired: false, adminRequired: false, description: 'SDK playground', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/plugin-kit', category: 'public', authRequired: false, adminRequired: false, description: 'Plugin kit', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/ui-components', category: 'public', authRequired: false, adminRequired: false, description: 'UI components', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/commands', category: 'public', authRequired: false, adminRequired: false, description: 'Commands browser', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/commands/:command_name', category: 'public', authRequired: false, adminRequired: false, description: 'Command detail', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/glossary', category: 'public', authRequired: false, adminRequired: false, description: 'Glossary', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/glossary/:slug', category: 'public', authRequired: false, adminRequired: false, description: 'Glossary term', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/cer', category: 'cer', authRequired: false, adminRequired: false, description: 'CER dashboard', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/cer/results', category: 'cer', authRequired: false, adminRequired: false, description: 'CER results', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/cer/results/:id', category: 'cer', authRequired: false, adminRequired: false, description: 'CER result detail', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/investigate', category: 'public', authRequired: false, adminRequired: false, description: 'Golden path investigation', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/learn/:type/:slug', category: 'public', authRequired: false, adminRequired: false, description: 'Learn/Try system', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/public/email', category: 'osint', authRequired: false, adminRequired: false, description: 'Public OSINT email', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/osint/public/email/:email', category: 'osint', authRequired: false, adminRequired: false, description: 'Public OSINT email investigate', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/demo', category: 'osint', authRequired: false, adminRequired: false, description: 'OSINT demo', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs/experiments', category: 'public', authRequired: false, adminRequired: false, description: 'Lab experiments catalog', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs/experiment/:id', category: 'public', authRequired: false, adminRequired: false, description: 'Lab experiment', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/labs/visitor-intelligence/demo', category: 'public', authRequired: false, adminRequired: false, description: 'Visitor intelligence demo', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs/glossary', category: 'public', authRequired: false, adminRequired: false, description: 'Labs glossary', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs/executor', category: 'public', authRequired: false, adminRequired: false, description: 'Labs executor', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs', category: 'public', authRequired: false, adminRequired: false, description: 'Labs index', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/labs/:id', category: 'public', authRequired: false, adminRequired: false, description: 'Lab detail', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'GET', path: '/labs/:id/sessions', category: 'public', authRequired: false, adminRequired: false, description: 'Lab sessions', expectedStatus: [200, 404], type: 'liveview' },
];

// ============================================================================
// HUB CORE ROUTES (authenticated /hub/* LiveView routes)
// ============================================================================

export const hubCoreRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Hub dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dashboard/visitors', category: 'hub', authRequired: true, adminRequired: false, description: 'Visitors dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/app', category: 'hub', authRequired: true, adminRequired: false, description: 'Investigation dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/revenue-dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Revenue dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/visitor-intelligence', category: 'visitor-intelligence', authRequired: true, adminRequired: false, description: 'Visitor intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/releases', category: 'hub', authRequired: true, adminRequired: false, description: 'Releases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/releases/:version', category: 'hub', authRequired: true, adminRequired: false, description: 'Release detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/browser-tasks', category: 'hub', authRequired: true, adminRequired: false, description: 'Browser tasks', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/observability', category: 'hub', authRequired: true, adminRequired: false, description: 'Observability', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/observability/platform', category: 'hub', authRequired: true, adminRequired: false, description: 'Platform observability', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/telemetry/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Telemetry dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/telemetry/metrics', category: 'hub', authRequired: true, adminRequired: false, description: 'Telemetry metrics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system-health-panel', category: 'hub', authRequired: true, adminRequired: false, description: 'System health panel', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/health-dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Health dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/health/platform', category: 'hub', authRequired: true, adminRequired: false, description: 'Platform health', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/health', category: 'hub', authRequired: true, adminRequired: false, description: 'System health', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/cpu', category: 'hub', authRequired: true, adminRequired: false, description: 'CPU dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/memory', category: 'hub', authRequired: true, adminRequired: false, description: 'Memory dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/storage', category: 'hub', authRequired: true, adminRequired: false, description: 'Storage dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/chaos', category: 'hub', authRequired: true, adminRequired: false, description: 'Chaos dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/command-center', category: 'hub', authRequired: true, adminRequired: false, description: 'System command center', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/system/mirror', category: 'hub', authRequired: true, adminRequired: false, description: 'System mirror', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/core/adaptive-system', category: 'hub', authRequired: true, adminRequired: false, description: 'Adaptive system', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/core/evolution-control', category: 'hub', authRequired: true, adminRequired: false, description: 'Evolution control', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/core/quantum-optimizer', category: 'hub', authRequired: true, adminRequired: false, description: 'Quantum optimizer', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/core/system-control', category: 'hub', authRequired: true, adminRequired: false, description: 'System control', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/docs/health', category: 'hub', authRequired: true, adminRequired: false, description: 'Docs health', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/routes/status', category: 'hub', authRequired: true, adminRequired: false, description: 'Route status', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/apps', category: 'hub', authRequired: true, adminRequired: false, description: 'Apps catalog', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/apps/:slug', category: 'hub', authRequired: true, adminRequired: false, description: 'App detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/bifurcation', category: 'hub', authRequired: true, adminRequired: false, description: 'Bifurcation dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/biological-systems', category: 'hub', authRequired: true, adminRequired: false, description: 'Biological systems', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/transcendence', category: 'hub', authRequired: true, adminRequired: false, description: 'Transcendence center', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/flowbite-ai', category: 'hub', authRequired: true, adminRequired: false, description: 'Flowbite AI', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/eliminator', category: 'hub', authRequired: true, adminRequired: false, description: 'Eliminator', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/singularity', category: 'hub', authRequired: true, adminRequired: false, description: 'Singularity', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/evo_stats', category: 'hub', authRequired: true, adminRequired: false, description: 'Evo stats', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/customer-discovery', category: 'hub', authRequired: true, adminRequired: false, description: 'Customer discovery', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/demo-run', category: 'hub', authRequired: true, adminRequired: false, description: 'Demo run', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/demo/end-to-end', category: 'hub', authRequired: true, adminRequired: false, description: 'End-to-end demo', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/voice-test', category: 'hub', authRequired: true, adminRequired: false, description: 'Voice test', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/audio/live', category: 'hub', authRequired: true, adminRequired: false, description: 'Live audio', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/chat', category: 'hub', authRequired: true, adminRequired: false, description: 'LLM IRC chat', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/multi-agent-chat', category: 'hub', authRequired: true, adminRequired: false, description: 'Multi-agent chat', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai-assistant', category: 'hub', authRequired: true, adminRequired: false, description: 'AI assistant', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'AI dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/claude-import', category: 'hub', authRequired: true, adminRequired: false, description: 'Claude import', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/crawler', category: 'hub', authRequired: true, adminRequired: false, description: 'Crawler dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/czech-crawler', category: 'hub', authRequired: true, adminRequired: false, description: 'Czech crawler', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/czech-entities', category: 'hub', authRequired: true, adminRequired: false, description: 'Czech entities', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/czech-registries', category: 'hub', authRequired: true, adminRequired: false, description: 'Czech registries', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/czech-registries/:registry', category: 'hub', authRequired: true, adminRequired: false, description: 'Czech registry', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/ab-results', category: 'hub', authRequired: true, adminRequired: false, description: 'A/B test results', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/database/performance', category: 'hub', authRequired: true, adminRequired: false, description: 'DB performance', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/adrs/run', category: 'hub', authRequired: true, adminRequired: false, description: 'ADR runner', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/power-graph', category: 'hub', authRequired: true, adminRequired: false, description: 'Power graph', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/meta/registry', category: 'hub', authRequired: true, adminRequired: false, description: 'Meta registry', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/autocrawler', category: 'hub', authRequired: true, adminRequired: false, description: 'AutoCrawler dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/knowledge/search', category: 'hub', authRequired: true, adminRequired: false, description: 'Knowledge search', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/commits', category: 'hub', authRequired: true, adminRequired: false, description: 'Git commits', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/commits/:sha', category: 'hub', authRequired: true, adminRequired: false, description: 'Commit detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/api', category: 'hub', authRequired: true, adminRequired: false, description: 'API dashboard', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB MYCELIAL & INTELLIGENCE ROUTES
// ============================================================================

export const hubMycelialRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/mycelial/dashboard', category: 'mycelial', authRequired: true, adminRequired: false, description: 'Mycelial dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mycelial/network', category: 'mycelial', authRequired: true, adminRequired: false, description: 'Mycelial network', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mycelial/bridge', category: 'mycelial', authRequired: true, adminRequired: false, description: 'Mycelial bridge', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mycelial/living', category: 'mycelial', authRequired: true, adminRequired: false, description: 'Living intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/orchestrator/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Orchestrator dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/queue/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Prompt queue', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Intelligence dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/quality', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Quality intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/debt', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Debt intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/integration', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Integration intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/healing', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Healing intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/fusion', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Intelligence fusion', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/intelligence/live', category: 'intelligence', authRequired: true, adminRequired: false, description: 'Live command center', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigation-pipeline', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigation pipeline', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/analytics/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Analytics dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/analytics/golden-path', category: 'hub', authRequired: true, adminRequired: false, description: 'Golden path analytics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/analytics/operations', category: 'hub', authRequired: true, adminRequired: false, description: 'Operations analytics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/autoevolve', category: 'hub', authRequired: true, adminRequired: false, description: 'AutoEvolve dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/autoheal', category: 'hub', authRequired: true, adminRequired: false, description: 'AutoHeal dashboard', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB KERNEL ROUTES
// ============================================================================

export const hubKernelRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/kernel', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel overview', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/overview', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel overview', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/blackboard', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel blackboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/agents', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel agents', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/llm', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel LLM', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/llm/comparison', category: 'kernel', authRequired: true, adminRequired: false, description: 'LLM comparison', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/llm/:backend', category: 'kernel', authRequired: true, adminRequired: false, description: 'LLM backend detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/system', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel system', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/routes', category: 'kernel', authRequired: true, adminRequired: false, description: 'Routes diagnostics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/operations', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel operations', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/operations/:id', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel operation detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/diagnostics', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel diagnostics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/adr', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel ADR', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/settings', category: 'kernel', authRequired: true, adminRequired: false, description: 'Kernel settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/kernel/ai-platform', category: 'kernel', authRequired: true, adminRequired: false, description: 'AI platform', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB DD ROUTES (Due Diligence)
// ============================================================================

export const hubDdRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/dd', category: 'dd', authRequired: true, adminRequired: false, description: 'DD dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/capital', category: 'dd', authRequired: true, adminRequired: false, description: 'DD capital intake', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/capital/:id', category: 'dd', authRequired: true, adminRequired: false, description: 'DD capital frame', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/investigate', category: 'dd', authRequired: true, adminRequired: false, description: 'DD quick investigate', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/cases', category: 'dd', authRequired: true, adminRequired: false, description: 'DD cases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/cases/new', category: 'dd', authRequired: true, adminRequired: false, description: 'DD new case', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/cases/:id', category: 'dd', authRequired: true, adminRequired: false, description: 'DD case detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/cases/:case_id/investigate', category: 'dd', authRequired: true, adminRequired: false, description: 'DD case investigate', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/entities', category: 'dd', authRequired: true, adminRequired: false, description: 'DD entities', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/entities/new', category: 'dd', authRequired: true, adminRequired: false, description: 'DD new entity', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/entities/:id', category: 'dd', authRequired: true, adminRequired: false, description: 'DD entity detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/graph', category: 'dd', authRequired: true, adminRequired: false, description: 'DD graph', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/pipeline', category: 'dd', authRequired: true, adminRequired: false, description: 'DD pipeline', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/dd/bulk', category: 'dd', authRequired: true, adminRequired: false, description: 'DD bulk', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB OSINT ROUTES
// ============================================================================

export const hubOsintRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/osint', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/investigate', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT investigate', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/investigate/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT investigation detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/reports', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT reports', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/reports/new', category: 'osint', authRequired: true, adminRequired: false, description: 'New OSINT report', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/reports/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT report detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/graph', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT graph', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/link-analysis', category: 'osint', authRequired: true, adminRequired: false, description: 'Link analysis', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/person/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT person', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/cases', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT cases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/cases/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT case detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/runs/:id/progress', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT run progress', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/investigations', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT investigations', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/investigations/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT investigation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/settings', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/health', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT health', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/tools', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT tools', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/tools/:category', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT tool category', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/tools/:category/:slug', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT tool detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/toolbox', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT toolbox', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/analyze', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT analyze', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/email', category: 'osint', authRequired: true, adminRequired: false, description: 'Email investigation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/darkweb', category: 'osint', authRequired: true, adminRequired: false, description: 'Dark web intelligence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/czech-legal', category: 'osint', authRequired: true, adminRequired: false, description: 'Czech legal OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/google-dorks', category: 'osint', authRequired: true, adminRequired: false, description: 'Google dorks', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/eu/providers', category: 'osint', authRequired: true, adminRequired: false, description: 'EU OSINT providers', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/social', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT social', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint/investor-demo', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT investor demo', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint-analytics', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT analytics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/osint-intelligence', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT intelligence', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB TOOL ROUTES (LLM, Prompts, Agents, Blackboard, etc.)
// ============================================================================

export const hubToolRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/llm', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM prompt library', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/dashboard', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/models', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM models', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/control', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM routing control', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/prompts', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM prompts', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/manager', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt manager', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/manager/:id', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt manager detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/llm/hub', category: 'llm', authRequired: true, adminRequired: false, description: 'LLM hub', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/prompt-ide', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt IDE', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/prompts', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt library', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/prompts/:prompt_id', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt run', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/prompts/:prompt_id/runs/:run_id', category: 'llm', authRequired: true, adminRequired: false, description: 'Prompt result', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/ide', category: 'hub', authRequired: true, adminRequired: false, description: 'IDE workspace', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agents', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent registry', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agents/:id', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/agent-monitoring', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent monitoring', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agent-management', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent management', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agent-coordination', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent coordination', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agent-performance', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent performance', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/agent-builder', category: 'agents', authRequired: true, adminRequired: false, description: 'Agent builder', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/blackboard', category: 'blackboard', authRequired: true, adminRequired: false, description: 'Blackboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/blackboard/frames', category: 'blackboard', authRequired: true, adminRequired: false, description: 'Blackboard frames', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/blackboard/docs', category: 'blackboard', authRequired: true, adminRequired: false, description: 'Blackboard docs', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/cognition', category: 'hub', authRequired: true, adminRequired: false, description: 'Cognition dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/cognition/traits', category: 'hub', authRequired: true, adminRequired: false, description: 'Cognition traits', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/cognition/modalities', category: 'hub', authRequired: true, adminRequired: false, description: 'Cognition modalities', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/prolog', category: 'hub', authRequired: true, adminRequired: false, description: 'Prolog engine', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/validation', category: 'hub', authRequired: true, adminRequired: false, description: 'Validation orchestrator', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/validation/sessions', category: 'hub', authRequired: true, adminRequired: false, description: 'Validation sessions', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/playground', category: 'hub', authRequired: true, adminRequired: false, description: 'Cognitive playground', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/adapters', category: 'hub', authRequired: true, adminRequired: false, description: 'Adapters', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/adapters/new', category: 'hub', authRequired: true, adminRequired: false, description: 'New adapter', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/migrations', category: 'hub', authRequired: true, adminRequired: false, description: 'Migrations', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/societies', category: 'hub', authRequired: true, adminRequired: false, description: 'Societies', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB ENTERPRISE & MARKET ROUTES
// ============================================================================

export const hubEnterpriseRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/enterprise', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise consolidation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/enterprise/financial', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise financial', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/enterprise/revenue', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise revenue', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/enterprise/risk', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise risk', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/enterprise/market', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise market', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/enterprise/dependencies', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise dependencies', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB OPS ROUTES (Operations Center)
// ============================================================================

export const hubOpsRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/ops', category: 'ops', authRequired: true, adminRequired: false, description: 'Operations center', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/navigator', category: 'ops', authRequired: true, adminRequired: false, description: 'Ops navigator', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/dashboard', category: 'ops', authRequired: true, adminRequired: false, description: 'Ops dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/white', category: 'ops', authRequired: true, adminRequired: false, description: 'White ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/gray', category: 'ops', authRequired: true, adminRequired: false, description: 'Gray ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/tactical', category: 'ops', authRequired: true, adminRequired: false, description: 'Tactical ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/strategic', category: 'ops', authRequired: true, adminRequired: false, description: 'Strategic ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/psychological', category: 'ops', authRequired: true, adminRequired: false, description: 'Psychological ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/cognitive', category: 'ops', authRequired: true, adminRequired: false, description: 'Cognitive ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/defensive', category: 'ops', authRequired: true, adminRequired: false, description: 'Defensive ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/recon', category: 'ops', authRequired: true, adminRequired: false, description: 'Recon ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/synthesis', category: 'ops', authRequired: true, adminRequired: false, description: 'Synthesis ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/black', category: 'ops', authRequired: true, adminRequired: false, description: 'Black ops', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/black/vault', category: 'ops', authRequired: true, adminRequired: false, description: 'Evidence vault', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ops/black/oversight', category: 'ops', authRequired: true, adminRequired: false, description: 'Oversight board', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HUB MISC ROUTES (Legal, Academy, Perimeter, Crisis, etc.)
// ============================================================================

export const hubMiscRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/hub/legal/performance', category: 'legal', authRequired: true, adminRequired: false, description: 'Legal performance', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/legal/cases', category: 'legal', authRequired: true, adminRequired: false, description: 'Legal cases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/legal/compliance', category: 'legal', authRequired: true, adminRequired: false, description: 'Legal compliance', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/legal/documents', category: 'legal', authRequired: true, adminRequired: false, description: 'Legal documents', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/academy', category: 'academy', authRequired: true, adminRequired: false, description: 'Academy dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/academy/cases', category: 'academy', authRequired: true, adminRequired: false, description: 'Academy cases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/academy/cases/:slug', category: 'academy', authRequired: true, adminRequired: false, description: 'Academy case', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/academy/cases/:slug/lab', category: 'academy', authRequired: true, adminRequired: false, description: 'Academy lab', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter', category: 'perimeter', authRequired: true, adminRequired: false, description: 'Perimeter dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter/assets', category: 'perimeter', authRequired: true, adminRequired: false, description: 'Perimeter assets', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter/assets/:asset_id', category: 'perimeter', authRequired: true, adminRequired: false, description: 'Perimeter asset detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter/rating/:domain', category: 'perimeter', authRequired: true, adminRequired: false, description: 'Security rating', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter/compliance', category: 'perimeter', authRequired: true, adminRequired: false, description: 'Perimeter compliance', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/perimeter/easm', category: 'perimeter', authRequired: true, adminRequired: false, description: 'EASM dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/devops/excellence', category: 'devops', authRequired: true, adminRequired: false, description: 'DevOps excellence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/crisis/simulation-lab', category: 'crisis', authRequired: true, adminRequired: false, description: 'Crisis simulation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/crisis/negotiation-trainer', category: 'crisis', authRequired: true, adminRequired: false, description: 'Negotiation trainer', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/crisis/emergency-response', category: 'crisis', authRequired: true, adminRequired: false, description: 'Emergency response', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai-sales-acceleration', category: 'hub', authRequired: true, adminRequired: false, description: 'AI sales acceleration', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/manipulation/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'Manipulation detection', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/billing', category: 'billing', authRequired: true, adminRequired: false, description: 'Hub billing', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/billing/analytics', category: 'billing', authRequired: true, adminRequired: false, description: 'Billing analytics', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/pricing', category: 'billing', authRequired: true, adminRequired: false, description: 'Hub pricing', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai-drift/dashboard', category: 'hub', authRequired: true, adminRequired: false, description: 'AI drift dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai-drift/production', category: 'hub', authRequired: true, adminRequired: false, description: 'AI drift production', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/ai-drift/hr', category: 'hub', authRequired: true, adminRequired: false, description: 'AI drift HR', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/settings/system', category: 'settings', authRequired: true, adminRequired: false, description: 'System settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/settings/users', category: 'settings', authRequired: true, adminRequired: false, description: 'User settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/settings/security', category: 'settings', authRequired: true, adminRequired: false, description: 'Security settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/settings/llm-providers', category: 'settings', authRequired: true, adminRequired: false, description: 'LLM providers', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/cer/dashboard', category: 'cer', authRequired: true, adminRequired: false, description: 'CER hub dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/archer-supreme', category: 'hub', authRequired: true, adminRequired: false, description: 'ARCHER Supreme', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigations', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigations', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigations/cases', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigation cases', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigations/console', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigation console', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigations/runs', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigation runs', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/workflows/monitor', category: 'hub', authRequired: true, adminRequired: false, description: 'Workflow monitor', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP hub', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/monitoring', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP monitoring', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/servers', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP servers', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/tools', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP tools', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/runs', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP runs', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/events', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP events', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/blackboard', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP blackboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/health', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP health', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/mcp/config', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP config', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/investigation', category: 'investigation', authRequired: true, adminRequired: false, description: 'Investigation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/evidence', category: 'investigation', authRequired: true, adminRequired: false, description: 'Evidence', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/graph', category: 'investigation', authRequired: true, adminRequired: false, description: 'Graph analysis', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/hub/disclosure', category: 'investigation', authRequired: true, adminRequired: false, description: 'Disclosure', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// ADMIN ROUTES (from router - additional)
// ============================================================================

export const adminExtendedRoutes: RouteDefinition[] = [
  // NOTE: /admin already in adminRoutes
  { method: 'GET', path: '/admin/console', category: 'admin', authRequired: true, adminRequired: true, description: 'Unified console', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/deploy', category: 'admin', authRequired: true, adminRequired: true, description: 'Deploy management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/traits', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin traits', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/modalities', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin modalities', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/quality-gates', category: 'admin', authRequired: true, adminRequired: true, description: 'Quality gates', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/hygiene', category: 'admin', authRequired: true, adminRequired: true, description: 'Hygiene', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/rollout', category: 'admin', authRequired: true, adminRequired: true, description: 'Rollout', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/chaos', category: 'admin', authRequired: true, adminRequired: true, description: 'Chaos engineering', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/observability', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin observability', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/safety-proofs', category: 'admin', authRequired: true, adminRequired: true, description: 'Safety proofs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/llm-pvm-repl', category: 'admin', authRequired: true, adminRequired: true, description: 'LLM-PVM REPL', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/llm/costs', category: 'admin', authRequired: true, adminRequired: true, description: 'LLM costs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/ops', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin ops', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/intelligence-export', category: 'admin', authRequired: true, adminRequired: true, description: 'Intel export', expectedStatus: [200, 302, 403], type: 'liveview' },
];

// ============================================================================
// MONITORING & SYSTEM ROUTES
// ============================================================================

export const monitoringRoutes: RouteDefinition[] = [
  { method: 'GET', path: '/monitoring/dashboard', category: 'monitoring', authRequired: true, adminRequired: false, description: 'Monitoring dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/monitoring/performance', category: 'monitoring', authRequired: true, adminRequired: false, description: 'Performance dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/system/monitoring', category: 'monitoring', authRequired: true, adminRequired: false, description: 'System monitoring', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// HEALTH & AUTH ROUTES (from router - additional)
// ============================================================================

export const healthExtendedRoutes: RouteDefinition[] = [
  // NOTE: /health, /health/live, /health/ready already in healthRoutes
  { method: 'GET', path: '/health.json', category: 'health', authRequired: false, adminRequired: false, description: 'Health JSON', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/metrics', category: 'health', authRequired: false, adminRequired: false, description: 'Prometheus metrics', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/auth/mfa/verify', category: 'auth', authRequired: false, adminRequired: false, description: 'MFA verify', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/sitemap.xml', category: 'health', authRequired: false, adminRequired: false, description: 'Sitemap XML', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/api/version', category: 'api', authRequired: false, adminRequired: false, description: 'API version', expectedStatus: [200], type: 'api' },
];

// ============================================================================
// ALL ROUTES COMBINED
// ============================================================================

// Deduplicate routes by method+path (keep first occurrence)
function deduplicateRoutes(routes: RouteDefinition[]): RouteDefinition[] {
  const seen = new Set<string>();
  return routes.filter((route) => {
    const key = `${route.method}:${route.path}`;
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

export const allRoutes: RouteDefinition[] = deduplicateRoutes([
  ...publicRoutes,
  ...publicLandingRoutes,
  ...authRoutes,
  ...dashboardRoutes,
  ...adminRoutes,
  ...adminExtendedRoutes,
  ...apiRoutes,
  ...osintRoutes,
  ...mcpRoutes,
  ...healthRoutes,
  ...healthExtendedRoutes,
  ...opsRoutes,
  ...billingRoutes,
  ...enterpriseRoutes,
  ...staticRoutes,
  ...hubCoreRoutes,
  ...hubMycelialRoutes,
  ...hubKernelRoutes,
  ...hubDdRoutes,
  ...hubOsintRoutes,
  ...hubToolRoutes,
  ...hubEnterpriseRoutes,
  ...hubOpsRoutes,
  ...hubMiscRoutes,
  ...monitoringRoutes,
]);

// ============================================================================
// ROUTE UTILITIES
// ============================================================================

/**
 * Get routes by category.
 */
export function getRoutesByCategory(category: RouteCategory): RouteDefinition[] {
  return allRoutes.filter((route) => route.category === category);
}

/**
 * Get routes by method.
 */
export function getRoutesByMethod(method: RouteDefinition['method']): RouteDefinition[] {
  return allRoutes.filter((route) => route.method === method);
}

/**
 * Get routes requiring authentication.
 */
export function getAuthRequiredRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => route.authRequired);
}

/**
 * Get public routes (no auth required).
 */
export function getPublicRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => !route.authRequired);
}

/**
 * Get admin-only routes.
 */
export function getAdminRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => route.adminRequired);
}

/**
 * Get routes by type.
 */
export function getRoutesByType(type: RouteType): RouteDefinition[] {
  return allRoutes.filter((route) => route.type === type);
}

/**
 * Total route count.
 */
export const totalRouteCount = allRoutes.length;

export default allRoutes;
