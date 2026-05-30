/**
 * Test data fixtures for Prismatic Platform E2E tests
 *
 * ARCHER SUPREME Mission: Comprehensive test data
 */

export const testUsers = {
  // New user for registration tests
  newUser: {
    email: `test-user-${Date.now()}@prismatic-test.com`,
    password: 'SecureTest123!@#',
    name: 'Test User',
    company: 'Prismatic Test Corp',
  },

  // Existing user for login tests
  existingUser: {
    email: 'e2e-test@prismatic.dev',
    password: 'E2ETestPassword123!',
    name: 'E2E Test User',
  },

  // Admin user for privileged operations
  adminUser: {
    email: 'admin@prismatic.dev',
    password: 'AdminPassword123!',
    name: 'Admin User',
  },
};

export const testInvestigations = {
  companySearch: {
    type: 'legal',
    query: 'Tesla Inc',
    expectedFields: ['company_name', 'registration_number', 'status'],
  },
  personSearch: {
    type: 'profile',
    query: 'John Smith',
    expectedFields: ['name', 'associated_companies'],
  },
  emailSearch: {
    type: 'email',
    query: 'contact@example.com',
    expectedFields: ['email', 'associated_domains'],
  },
};

export const testConsole = {
  providers: ['openai', 'anthropic', 'ollama', 'openrouter'],
  defaultModel: 'gpt-4o',
  testPrompts: [
    'Hello, how are you?',
    'Explain quantum computing in simple terms',
    'Write a haiku about programming',
  ],
  temperatureRange: { min: 0, max: 2 },
  maxTokensRange: { min: 1, max: 4096 },
};

export const routes = {
  // Public routes
  home: '/',
  login: '/login',
  register: '/auth/register',
  forgotPassword: '/forgot-password',

  // Authenticated routes
  dashboard: '/dashboard',
  investigations: '/investigations',
  newInvestigation: '/investigations/new',
  adapters: '/adapters',
  settings: '/settings',
  profile: '/profile',

  // Dev routes
  console: '/dev/console',

  // System routes
  systemCpu: '/system/cpu',
  systemMemory: '/system/memory',
  systemStorage: '/system/storage',

  // Analytics routes
  analyticsOperations: '/analytics/operations',
  analyticsLatency: '/analytics/latency',

  // AI Drift routes
  driftDashboard: '/drift?tenant_id=default',
  driftAnalysis: '/drift/analysis?tenant_id=default',
  driftGovernance: '/drift/governance?tenant_id=default',
  driftSystems: '/drift/systems?tenant_id=default',
  driftBaselines: '/drift/baselines?tenant_id=default',
  driftAlerts: '/drift/alerts?tenant_id=default',
  driftEvents: '/drift/events?tenant_id=default',
  driftHr: '/drift/hr?tenant_id=default',
  driftDocs: '/drift/docs?tenant_id=default',

  // Control Tower routes (AI Drift Standalone - port 4003)
  // Note: Control Tower is the main dashboard on standalone
  controlTower: '/dashboard',
  controlTowerAnalytics: '/analytics',
  controlTowerAlerts: '/alerts',
  controlTowerPreview: '/preview',
};

export const selectors = {
  // Navigation
  nav: {
    dashboard: '[data-test="nav-dashboard"]',
    investigations: '[data-test="nav-investigations"]',
    adapters: '[data-test="nav-adapters"]',
    settings: '[data-test="nav-settings"]',
    userMenu: '[data-test="user-menu"]',
    logout: '[data-test="logout"]',
  },

  // Auth forms (LoginLive uses plain field names)
  auth: {
    emailInput: 'input[name="email"]',
    passwordInput: 'input[name="password"]',
    confirmPasswordInput: 'input[name="password_confirmation"]',
    nameInput: 'input[name="name"]',
    submitButton: 'button[type="submit"]',
    registerLink: '[data-test="register-link"]',
    loginLink: '[data-test="login-link"]',
    forgotPasswordLink: '[data-test="forgot-password-link"]',
  },

  // Registration form (Auth.RegisterLive uses changeset-scoped `user[...]` field
  // names and a required terms-acceptance checkbox; there is no confirm-password field).
  register: {
    nameInput: 'input[name="user[name]"]',
    emailInput: 'input[name="user[email]"]',
    passwordInput: 'input[name="user[password]"]',
    termsCheckbox: 'input[name="user[terms_accepted]"]',
    submitButton: '#registration_form button[type="submit"]',
  },

  // Console
  console: {
    providerSelect: 'select[name="provider"]',
    modelInput: 'input[name="model"]',
    temperatureInput: 'input[name="temperature"]',
    maxTokensInput: 'input[name="max_tokens"]',
    systemPromptTextarea: 'textarea[name="system_prompt"]',
    fileContextTextarea: 'textarea[name="file_context"]',
    messageInput: 'textarea[name="message"]',
    sendButton: 'button[type="submit"]',
    clearChatButton: 'button:has-text("Clear Chat")',
    chatMessages: '[data-test="chat-messages"]',
    streamingIndicator: '[data-test="streaming"]',
  },

  // Dashboard
  dashboard: {
    healthStatus: '[data-test="health-status"]',
    operationsChart: '[data-test="operations-chart"]',
    latencyChart: '[data-test="latency-chart"]',
    adapterList: '[data-test="adapter-list"]',
  },

  // Control Tower Dashboard (actual data-testid hooks from control_tower_live.ex)
  controlTower: {
    // Page structure
    dashboardMain: '[data-testid="dashboard-main"]',
    kpiRow: '[data-testid="kpi-row"]',

    // Error handling
    dashboardError: '[data-testid="dashboard-error"]',
    errorMessage: '[data-testid="error-message"]',
    errorRetryButton: '[data-testid="error-retry-button"]',

    // KPI cards (4 cards with dynamic testid - ALIGNED WITH ACTUAL APP)
    kpiTotalRunsValue: '[data-testid="kpi-total-runs-value"]',
    kpiInProgressValue: '[data-testid="kpi-in-progress-value"]',
    kpiFailedRunsValue: '[data-testid="kpi-failed-runs-value"]',
    kpiModuleTypesValue: '[data-testid="kpi-module-types-value"]',

    // Recent runs table
    recentRunsTable: '[data-testid="recent-runs-table"]',
    viewAllRunsLink: '[data-testid="view-all-runs-link"]',
    goToModulesLink: '[data-testid="go-to-modules-link"]',
    runRow: '[data-testid="run-row"]',
    runIdLink: '[data-testid="run-id-link"]',
    runModuleType: '[data-testid="run-module-type"]',
    runStatus: '[data-testid="run-status"]',
    runStartedAt: '[data-testid="run-started-at"]',
  },

  // Investigations
  investigations: {
    searchInput: 'input[name="search"]',
    typeFilter: 'select[name="type"]',
    newButton: '[data-test="new-investigation"]',
    resultsList: '[data-test="results-list"]',
    investigationCard: '[data-test="investigation-card"]',
  },

  // Common
  common: {
    loadingSpinner: '[data-test="loading"]',
    errorAlert: '[data-test="error-alert"]',
    successAlert: '[data-test="success-alert"]',
    modal: '[data-test="modal"]',
    modalClose: '[data-test="modal-close"]',
  },

  // AI Drift Analysis (35 data-testid hooks from analysis_live.ex)
  driftAnalysis: {
    // Page structure
    pageHeader: '[data-testid="page-header"]',
    pageTitle: '[data-testid="page-title"]',
    pageSubtitle: '[data-testid="page-subtitle"]',

    // Error/Success banners
    errorBanner: '[data-testid="error-banner"]',
    errorMessage: '[data-testid="error-message"]',
    errorRequestId: '[data-testid="error-request-id"]',
    errorDismiss: '[data-testid="error-dismiss"]',
    successBanner: '[data-testid="success-banner"]',
    successMessage: '[data-testid="success-message"]',
    successDismiss: '[data-testid="success-dismiss"]',

    // System selection
    systemSelect: '[data-testid="system-select"]',
    systemOptionPrefix: '[data-testid^="system-option-"]', // Use with specific ID

    // Baseline selection
    baselineSelect: '[data-testid="baseline-select"]',
    baselineOptionPrefix: '[data-testid^="baseline-option-"]', // Use with specific ID
    baselineNoData: '[data-testid="baseline-no-data"]',

    // File upload
    eventsFileUpload: '[data-testid="events-file-upload"]',
    uploadButton: '[data-testid="upload-button"]',
    uploadButtonLoading: '[data-testid="upload-button-loading"]',
    uploadButtonText: '[data-testid="upload-button-text"]',

    // Analysis controls
    analysisButton: '[data-testid="analysis-button"]',
    analysisButtonLoading: '[data-testid="analysis-button-loading"]',
    analysisButtonText: '[data-testid="analysis-button-text"]',

    // Upload result
    uploadResult: '[data-testid="upload-result"]',
    uploadBatchId: '[data-testid="upload-batch-id"]',
    uploadRecordCount: '[data-testid="upload-record-count"]',
    uploadTenantId: '[data-testid="upload-tenant-id"]',

    // Analysis result
    analysisResult: '[data-testid="analysis-result"]',
    analysisDriftScore: '[data-testid="analysis-drift-score"]',
    analysisStatus: '[data-testid="analysis-status"]',
    analysisStatusBadge: '[data-testid="analysis-status-badge"]',
    analysisDetails: '[data-testid="analysis-details"]',
  },
};

/**
 * AI Drift Standalone Configuration
 *
 * AI Drift runs on port 4003, separate from the main Prismatic platform (port 4000).
 * This is intentionally different from the global Playwright baseURL config to support
 * testing both the main platform and AI Drift standalone in the same test suite.
 *
 * Environment variables (in priority order):
 * 1. PLAYWRIGHT_AI_DRIFT_BASE_URL - Playwright-specific AI Drift base URL
 * 2. BASE_URL - General base URL override (CI/CD fallback)
 * 3. Default: http://localhost:4003
 */
export const AI_DRIFT_BASE_URL = process.env.PLAYWRIGHT_AI_DRIFT_BASE_URL || process.env.BASE_URL || 'http://localhost:4003';

// AI Drift test data
export const testDriftData = {
  system: {
    name: 'Test HR Decision System',
    description: 'E2E test system for Playwright',
    type: 'hr_decision',
    tenant_id: 'default',
  },
  baseline: {
    name: 'Test Baseline Q1 2026',
    description: 'E2E test baseline',
    version: '1.0.0',
  },
  events: [
    {
      event_type: 'inference',
      timestamp: '2026-02-28T10:00:00Z',
      payload: {
        input: { feature1: 0.7, feature2: 0.6 },
        output: { prediction: 0.8 },
      },
    },
    {
      event_type: 'inference',
      timestamp: '2026-02-28T10:05:00Z',
      payload: {
        input: { feature1: 0.65, feature2: 0.72 },
        output: { prediction: 0.85 },
      },
    },
  ],
};
