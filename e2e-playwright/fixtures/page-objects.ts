import { Page, expect } from '@playwright/test';
import { selectors, routes, testDriftData, AI_DRIFT_BASE_URL } from './test-data';

/**
 * Base page object with common functionality
 */
export class BasePage {
  constructor(protected page: Page) {}

  async goto(path: string) {
    await this.page.goto(path);
  }

  async waitForPageLoad() {
    // Use domcontentloaded for better cross-browser compatibility
    // Firefox and WebKit have different network idle characteristics than Chromium
    await this.page.waitForLoadState('domcontentloaded');
  }

  async expectUrl(path: string) {
    await expect(this.page).toHaveURL(new RegExp(path));
  }

  async expectVisible(selector: string) {
    await expect(this.page.locator(selector)).toBeVisible();
  }

  async expectText(selector: string, text: string) {
    await expect(this.page.locator(selector)).toContainText(text);
  }
}

/**
 * Authentication page object
 */
export class AuthPage extends BasePage {
  async gotoLogin() {
    await this.goto(routes.login);
  }

  async gotoRegister() {
    await this.goto(routes.register);
  }

  async fillEmail(email: string) {
    await this.page.fill(selectors.auth.emailInput, email);
  }

  async fillPassword(password: string) {
    await this.page.fill(selectors.auth.passwordInput, password);
  }

  async fillConfirmPassword(password: string) {
    await this.page.fill(selectors.auth.confirmPasswordInput, password);
  }

  async fillName(name: string) {
    await this.page.fill(selectors.auth.nameInput, name);
  }

  async submitForm() {
    await this.page.click(selectors.auth.submitButton);
  }

  // Registration form helpers — Auth.RegisterLive uses changeset-scoped field
  // names (`user[...]`) and a required terms checkbox, so registration needs its
  // own selectors distinct from the shared login `auth` selectors.
  async fillRegisterName(name: string) {
    await this.page.fill(selectors.register.nameInput, name);
  }

  async fillRegisterEmail(email: string) {
    await this.page.fill(selectors.register.emailInput, email);
  }

  async fillRegisterPassword(password: string) {
    await this.page.fill(selectors.register.passwordInput, password);
  }

  async acceptTerms() {
    await this.page.check(selectors.register.termsCheckbox);
  }

  async submitRegister() {
    await this.page.click(selectors.register.submitButton);
  }

  async login(email: string, password: string) {
    await this.gotoLogin();
    await this.fillEmail(email);
    await this.fillPassword(password);
    await this.submitForm();
    await this.waitForPageLoad();
  }

  async register(email: string, password: string, name: string) {
    await this.gotoRegister();
    await this.fillRegisterName(name);
    await this.fillRegisterEmail(email);
    await this.fillRegisterPassword(password);
    await this.acceptTerms();
    await this.submitRegister();
    await this.waitForPageLoad();
  }

  async expectLoginSuccess() {
    await this.expectUrl(routes.dashboard);
  }

  async expectRegistrationSuccess() {
    // After registration, user should be redirected to dashboard or verification page
    await expect(this.page).toHaveURL(/(dashboard|verify)/);
  }

  async expectLoginError(message?: string) {
    await this.expectVisible(selectors.common.errorAlert);
    if (message) {
      await this.expectText(selectors.common.errorAlert, message);
    }
  }
}

/**
 * Dashboard page object
 */
export class DashboardPage extends BasePage {
  async goto() {
    await super.goto(routes.dashboard);
  }

  async expectDashboardLoaded() {
    await this.waitForPageLoad();
    // Dashboard should have main content visible
    await expect(this.page.locator('main')).toBeVisible();
  }

  async expectHealthStatus() {
    await this.expectVisible(selectors.dashboard.healthStatus);
  }

  async clickInvestigations() {
    await this.page.click(selectors.nav.investigations);
  }

  async clickAdapters() {
    await this.page.click(selectors.nav.adapters);
  }
}

/**
 * Control Tower Dashboard page object
 *
 * ARCHER SUPREME Mission: Complete E2E coverage for Control Tower Dashboard
 * Uses actual data-testid hooks from control_tower_live.ex
 *
 * Port Configuration:
 * - AI Drift Standalone runs on port 4003 (this system)
 * - Main Prismatic Platform runs on port 4000 (different system)
 * - Uses AI_DRIFT_BASE_URL constant to ensure consistent targeting
 */
export class ControlTowerPage extends BasePage {
  async goto(tenantId: string = 'default') {
    await super.goto(`${AI_DRIFT_BASE_URL}${routes.controlTower}?tenant_id=${tenantId}`);
  }

  async gotoWithoutTenant() {
    await super.goto(`${AI_DRIFT_BASE_URL}${routes.controlTower}`);
  }

  async expectPageLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator(selectors.controlTower.dashboardMain)).toBeVisible();
    await expect(this.page.locator(selectors.controlTower.kpiRow)).toBeVisible();
  }

  // Error handling
  async expectErrorBanner(message?: string) {
    await expect(this.page.locator(selectors.controlTower.dashboardError)).toBeVisible();

    if (message) {
      await expect(this.page.locator(selectors.controlTower.errorMessage))
        .toContainText(message);
    }
  }

  async retryAfterError() {
    await this.page.click(selectors.controlTower.errorRetryButton);
  }

  async expectNoError() {
    await expect(this.page.locator(selectors.controlTower.dashboardError)).not.toBeVisible();
  }

  // KPI card validation
  async expectAllKpiCardsLoaded() {
    await expect(this.page.locator(selectors.controlTower.kpiTotalRunsValue)).toBeVisible();
    await expect(this.page.locator(selectors.controlTower.kpiInProgressValue)).toBeVisible();
    await expect(this.page.locator(selectors.controlTower.kpiFailedRunsValue)).toBeVisible();
    await expect(this.page.locator(selectors.controlTower.kpiModuleTypesValue)).toBeVisible();
  }

  async getKpiTotalRunsValue(): Promise<string> {
    const text = await this.page.locator(selectors.controlTower.kpiTotalRunsValue).textContent();
    return (text && text.trim()) || '0';
  }

  async getKpiInProgressValue(): Promise<string> {
    const text = await this.page.locator(selectors.controlTower.kpiInProgressValue).textContent();
    return (text && text.trim()) || '0';
  }

  async getKpiFailedRunsValue(): Promise<string> {
    const text = await this.page.locator(selectors.controlTower.kpiFailedRunsValue).textContent();
    return (text && text.trim()) || '0';
  }

  async getKpiModuleTypesValue(): Promise<string> {
    const text = await this.page.locator(selectors.controlTower.kpiModuleTypesValue).textContent();
    return (text && text.trim()) || '0';
  }

  async expectKpiValuesNumeric() {
    const totalRuns = await this.getKpiTotalRunsValue();
    const inProgress = await this.getKpiInProgressValue();
    const failedRuns = await this.getKpiFailedRunsValue();
    const moduleTypes = await this.getKpiModuleTypesValue();

    // All values should be numeric and >= 0
    expect(parseInt(totalRuns)).toBeGreaterThanOrEqual(0);
    expect(parseInt(inProgress)).toBeGreaterThanOrEqual(0);
    expect(parseInt(failedRuns)).toBeGreaterThanOrEqual(0);
    expect(parseInt(moduleTypes)).toBeGreaterThanOrEqual(0);
  }

  // Recent runs table validation
  async expectRecentRunsTable() {
    await expect(this.page.locator(selectors.controlTower.recentRunsTable)).toBeVisible();
  }

  async expectRecentRunsHaveData() {
    await this.expectRecentRunsTable();

    // Table should have run rows
    const runRows = await this.page.locator(selectors.controlTower.runRow).count();
    expect(runRows).toBeGreaterThan(0);
  }

  async getRecentRunsCount(): Promise<number> {
    const runRows = await this.page.locator(selectors.controlTower.runRow).count();
    return runRows;
  }

  async clickViewAllRuns() {
    await this.page.click(selectors.controlTower.viewAllRunsLink);
  }

  async clickGoToModules() {
    await this.page.click(selectors.controlTower.goToModulesLink);
  }

  // Tenant context validation
  async expectTenantContext(tenantId: string) {
    await expect(this.page).toHaveURL(new RegExp(`tenant_id=${tenantId}`));
  }

  // Complete workflow helper
  async expectDashboardHealthy() {
    await this.expectPageLoaded();
    await this.expectNoError();
    await this.expectAllKpiCardsLoaded();
    await this.expectKpiValuesNumeric();
  }
}

/**
 * Console page object (Code Console / LLM Chat)
 */
export class ConsolePage extends BasePage {
  async goto() {
    await super.goto(routes.console);
  }

  async expectConsoleLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator('text=Code Console')).toBeVisible();
  }

  async selectProvider(provider: string) {
    await this.page.selectOption(selectors.console.providerSelect, provider);
  }

  async setModel(model: string) {
    await this.page.fill(selectors.console.modelInput, model);
  }

  async setTemperature(temperature: number) {
    await this.page.fill(selectors.console.temperatureInput, String(temperature));
  }

  async setMaxTokens(tokens: number) {
    await this.page.fill(selectors.console.maxTokensInput, String(tokens));
  }

  async setSystemPrompt(prompt: string) {
    await this.page.fill(selectors.console.systemPromptTextarea, prompt);
  }

  async setFileContext(context: string) {
    await this.page.fill(selectors.console.fileContextTextarea, context);
  }

  async sendMessage(message: string) {
    await this.page.fill(selectors.console.messageInput, message);
    await this.page.click(selectors.console.sendButton);
  }

  async clearChat() {
    await this.page.click(selectors.console.clearChatButton);
  }

  async expectProviderHeader(provider: string) {
    await expect(this.page.locator('body')).toContainText(new RegExp(provider, 'i'));
  }

  async expectModelInHeader(model: string) {
    await expect(this.page.locator('body')).toContainText(model);
  }

  async expectTemperatureInHeader(temp: string) {
    await expect(this.page.locator('body')).toContainText(`Temperature: ${temp}`);
  }
}

/**
 * Investigations page object
 */
export class InvestigationsPage extends BasePage {
  async goto() {
    await super.goto(routes.investigations);
  }

  async gotoNew() {
    await super.goto(routes.newInvestigation);
  }

  async expectInvestigationsLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator('main')).toBeVisible();
  }

  async search(query: string) {
    await this.page.fill(selectors.investigations.searchInput, query);
    await this.page.press(selectors.investigations.searchInput, 'Enter');
  }

  async filterByType(type: string) {
    await this.page.selectOption(selectors.investigations.typeFilter, type);
  }

  async clickNewInvestigation() {
    await this.page.click(selectors.investigations.newButton);
  }

  async expectResults() {
    await this.expectVisible(selectors.investigations.resultsList);
  }
}

/**
 * AI Drift Analysis page object
 *
 * ARCHER SUPREME Mission: Complete E2E coverage for Analysis workflow
 * Utilizes all 35 data-testid hooks from analysis_live.ex
 */
export class AnalysisPage extends BasePage {
  async goto() {
    await super.goto(routes.driftAnalysis);
  }

  async expectPageLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator(selectors.driftAnalysis.pageHeader)).toBeVisible();
    await expect(this.page.locator(selectors.driftAnalysis.pageTitle)).toContainText('Drift Analysis');
  }

  // System selection
  async selectSystem(systemId: string) {
    await this.page.selectOption(selectors.driftAnalysis.systemSelect, systemId);
  }

  async expectSystemSelected(systemId: string) {
    const value = await this.page.locator(selectors.driftAnalysis.systemSelect).inputValue();
    expect(value).toBe(systemId);
  }

  // Baseline selection
  async selectBaseline(baselineId: string) {
    await this.page.selectOption(selectors.driftAnalysis.baselineSelect, baselineId);
  }

  async expectBaselineSelected(baselineId: string) {
    const value = await this.page.locator(selectors.driftAnalysis.baselineSelect).inputValue();
    expect(value).toBe(baselineId);
  }

  async expectBaselineDisabled() {
    await expect(this.page.locator(selectors.driftAnalysis.baselineSelect)).toBeDisabled();
  }

  async expectBaselineNoData() {
    await expect(this.page.locator(selectors.driftAnalysis.baselineNoData)).toBeVisible();
  }

  // File upload
  async uploadEventsFile(events: any[]) {
    const fileContent = JSON.stringify({ events });
    await this.page.setInputFiles(selectors.driftAnalysis.eventsFileUpload, {
      name: 'test-events.json',
      mimeType: 'application/json',
      buffer: Buffer.from(fileContent),
    });
  }

  async clickUploadButton() {
    await this.page.click(selectors.driftAnalysis.uploadButton);
  }

  async expectUploadButtonLoading() {
    await expect(this.page.locator(selectors.driftAnalysis.uploadButtonLoading)).toBeVisible();
  }

  async expectUploadButtonNotLoading() {
    await expect(this.page.locator(selectors.driftAnalysis.uploadButtonLoading)).not.toBeVisible();
  }

  // Upload result
  async expectUploadSuccess() {
    await expect(this.page.locator(selectors.driftAnalysis.uploadResult)).toBeVisible();
    await expect(this.page.locator(selectors.driftAnalysis.uploadBatchId)).toBeVisible();
  }

  async getUploadBatchId(): Promise<string> {
    const text = await this.page.locator(selectors.driftAnalysis.uploadBatchId).textContent();
    return (text && text.replace('Batch ID: ', '').trim()) || '';
  }

  async expectRecordCount(count: number) {
    await expect(this.page.locator(selectors.driftAnalysis.uploadRecordCount))
      .toContainText(`${count} record${count !== 1 ? 's' : ''}`);
  }

  // Analysis
  async clickAnalyzeButton() {
    await this.page.click(selectors.driftAnalysis.analysisButton);
  }

  async expectAnalysisButtonLoading() {
    await expect(this.page.locator(selectors.driftAnalysis.analysisButtonLoading)).toBeVisible();
  }

  async expectAnalysisButtonNotLoading() {
    await expect(this.page.locator(selectors.driftAnalysis.analysisButtonLoading)).not.toBeVisible();
  }

  // Analysis result
  async expectAnalysisSuccess() {
    await expect(this.page.locator(selectors.driftAnalysis.analysisResult)).toBeVisible();
    await expect(this.page.locator(selectors.driftAnalysis.analysisDriftScore)).toBeVisible();
  }

  async getDriftScore(): Promise<string> {
    const text = await this.page.locator(selectors.driftAnalysis.analysisDriftScore).textContent();
    return (text && text.replace('Drift Score: ', '').trim()) || '';
  }

  async expectStatusBadge(status: 'no_drift' | 'minor_drift' | 'moderate_drift' | 'severe_drift') {
    await expect(this.page.locator(selectors.driftAnalysis.analysisStatusBadge))
      .toBeVisible();

    const statusText = await this.page.locator(selectors.driftAnalysis.analysisStatus).textContent();
    expect(statusText && statusText.toLowerCase()).toContain(status.replace('_', ' '));
  }

  // Error handling
  async expectErrorBanner(message?: string) {
    await expect(this.page.locator(selectors.driftAnalysis.errorBanner)).toBeVisible();

    if (message) {
      await expect(this.page.locator(selectors.driftAnalysis.errorMessage))
        .toContainText(message);
    }
  }

  async expectErrorRequestId(requestId?: string) {
    await expect(this.page.locator(selectors.driftAnalysis.errorRequestId)).toBeVisible();

    if (requestId) {
      await expect(this.page.locator(selectors.driftAnalysis.errorRequestId))
        .toContainText(requestId);
    }
  }

  async dismissError() {
    await this.page.click(selectors.driftAnalysis.errorDismiss);
  }

  async expectNoError() {
    await expect(this.page.locator(selectors.driftAnalysis.errorBanner)).not.toBeVisible();
  }

  // Success handling
  async expectSuccessBanner(message?: string) {
    await expect(this.page.locator(selectors.driftAnalysis.successBanner)).toBeVisible();

    if (message) {
      await expect(this.page.locator(selectors.driftAnalysis.successMessage))
        .toContainText(message);
    }
  }

  async dismissSuccess() {
    await this.page.click(selectors.driftAnalysis.successDismiss);
  }

  // Complete workflow helpers
  async completeUploadWorkflow(systemId: string, baselineId: string, events: any[]) {
    await this.expectPageLoaded();
    await this.selectSystem(systemId);
    await this.selectBaseline(baselineId);
    await this.uploadEventsFile(events);
    await this.clickUploadButton();
    await this.expectUploadSuccess();
  }

  async completeAnalysisWorkflow(systemId: string, baselineId: string, events: any[]) {
    await this.completeUploadWorkflow(systemId, baselineId, events);
    await this.clickAnalyzeButton();
    await this.expectAnalysisSuccess();
  }
}
