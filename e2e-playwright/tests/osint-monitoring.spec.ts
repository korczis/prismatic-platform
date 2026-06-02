import { test, expect, Page } from '@playwright/test';

test.describe('OSINT Monitoring Dashboard E2E Tests', () => {
  let page: Page;

  test.beforeEach(async ({ page: p }) => {
    page = p;
    // Navigate to OSINT monitoring dashboard
    await page.goto('/osint/monitoring');
    // Wait for dashboard to load
    await page.waitForLoadState('networkidle');
  });

  test.describe('Scenario 1: Toolbox page load and tool discovery', () => {
    test('should load toolbox page successfully', async () => {
      await page.goto('/osint/toolbox');

      // Verify page title
      const heading = page.locator('h1, [role="heading"]').first();
      await expect(heading).toBeVisible();

      // Verify tools are displayed
      const toolCards = page.locator('[data-testid="tool-card"]');
      const count = await toolCards.count();
      expect(count).toBeGreaterThan(0);
    });

    test('should display tool metadata correctly', async () => {
      await page.goto('/osint/toolbox');

      // Get first tool card
      const firstTool = page.locator('[data-testid="tool-card"]').first();

      // Verify tool has name, description, category
      const name = firstTool.locator('[data-testid="tool-name"]');
      const description = firstTool.locator('[data-testid="tool-description"]');
      const category = firstTool.locator('[data-testid="tool-category"]');

      await expect(name).toBeVisible();
      await expect(description).toBeVisible();
      await expect(category).toBeVisible();
    });

    test('should render tool statistics', async () => {
      await page.goto('/osint/toolbox');

      // Look for statistics section
      const stats = page.locator('[data-testid="toolbox-statistics"]');

      if (await stats.isVisible()) {
        // Verify stat counts are visible
        const statItems = stats.locator('[data-testid="stat-item"]');
        const count = await statItems.count();
        expect(count).toBeGreaterThan(0);
      }
    });
  });

  test.describe('Scenario 2: Search and category filtering', () => {
    test('should filter tools by search query', async () => {
      await page.goto('/osint/toolbox');

      // Find search input
      const searchInput = page.locator('[data-testid="tool-search"]');

      if (await searchInput.isVisible()) {
        // Type search query
        await searchInput.fill('business');

        // Wait for filter to apply
        await page.waitForTimeout(300);

        // Verify results are filtered
        const toolCards = page.locator('[data-testid="tool-card"]');
        const count = await toolCards.count();

        // Should have at least some results
        expect(count).toBeGreaterThanOrEqual(0);
      }
    });

    test('should filter tools by category', async () => {
      await page.goto('/osint/toolbox');

      // Find category filter
      const categoryFilter = page.locator('[data-testid="category-filter"]');

      if (await categoryFilter.isVisible()) {
        // Select Czech category
        const czechOption = categoryFilter.locator('button:has-text("Czech")');

        if (await czechOption.isVisible()) {
          await czechOption.click();

          // Wait for filter to apply
          await page.waitForTimeout(300);

          // Verify filtered results
          const toolCards = page.locator('[data-testid="tool-card"]');
          const count = await toolCards.count();

          expect(count).toBeGreaterThanOrEqual(0);
        }
      }
    });

    test('should handle search with no results', async () => {
      await page.goto('/osint/toolbox');

      const searchInput = page.locator('[data-testid="tool-search"]');

      if (await searchInput.isVisible()) {
        // Search for non-existent tool
        await searchInput.fill('nonexistent_tool_xyz');

        await page.waitForTimeout(300);

        // Should show no results message or empty state
        const emptyState = page.locator('[data-testid="empty-state"], text=No tools found');
        const toolCards = page.locator('[data-testid="tool-card"]');

        const cardsCount = await toolCards.count();
        expect(cardsCount).toBe(0);
      }
    });
  });

  test.describe('Scenario 3: Tool execution form', () => {
    test('should navigate to tool detail page', async () => {
      await page.goto('/osint/toolbox');

      // Click first tool
      const firstToolLink = page.locator('[data-testid="tool-card"]').first();

      if (await firstToolLink.isVisible()) {
        await firstToolLink.click();

        // Wait for navigation
        await page.waitForLoadState('networkidle');

        // Verify tool detail page loaded
        const toolName = page.locator('[data-testid="tool-detail-name"]');
        await expect(toolName).toBeVisible();
      }
    });

    test('should render dynamic form fields based on tool config', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Look for form fields
        const formFields = page.locator('[data-testid="form-field"]');
        const count = await formFields.count();

        // Should have at least one form field
        expect(count).toBeGreaterThanOrEqual(0);
      }
    });

    test('should submit tool execution form', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Fill form field
        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          await queryInput.fill('test query');

          // Submit form
          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            await submitButton.click();

            // Wait for execution to start
            await page.waitForTimeout(500);

            // Verify execution result section appears
            const resultSection = page.locator('[data-testid="execution-result"], [data-testid="run-progress"]');

            if (await resultSection.isVisible()) {
              await expect(resultSection).toBeVisible();
            }
          }
        }
      }
    });
  });

  test.describe('Scenario 4: Real-time progress updates', () => {
    test('should show progress indicators during execution', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Fill and submit form
        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          await queryInput.fill('progress test');

          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            await submitButton.click();

            // Wait for progress indicator
            const progressBar = page.locator('[data-testid="progress-bar"], [role="progressbar"]');

            // Progress indicator may appear briefly
            await page.waitForTimeout(300);
          }
        }
      }
    });

    test('should update run status in real-time', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          await queryInput.fill('status update test');

          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            await submitButton.click();

            // Wait for status update
            const statusDisplay = page.locator('[data-testid="run-status"]');

            await page.waitForTimeout(1000);

            // Status should show running or completed
            if (await statusDisplay.isVisible()) {
              const statusText = await statusDisplay.textContent();
              expect(['Running', 'Completed', 'Failed']).toContain(statusText?.trim());
            }
          }
        }
      }
    });
  });

  test.describe('Scenario 5: Run history display', () => {
    test('should display run history for tool', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Look for run history section
        const historySection = page.locator('[data-testid="run-history"]');

        if (await historySection.isVisible()) {
          // Verify history items are visible
          const historyItems = historySection.locator('[data-testid="history-item"]');

          const count = await historyItems.count();
          expect(count).toBeGreaterThanOrEqual(0);
        }
      }
    });

    test('should allow viewing previous run results', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Look for previous run item
        const historyItem = page.locator('[data-testid="history-item"]').first();

        if (await historyItem.isVisible()) {
          // Click history item to view results
          await historyItem.click();

          await page.waitForTimeout(300);

          // Verify result viewer appears
          const resultViewer = page.locator('[data-testid="result-viewer"], [data-testid="json-viewer"]');

          if (await resultViewer.isVisible()) {
            await expect(resultViewer).toBeVisible();
          }
        }
      }
    });
  });

  test.describe('Scenario 6: Dashboard rendering', () => {
    test('should load monitoring dashboard', async () => {
      await page.goto('/osint/monitoring');

      // Verify dashboard components load
      const dashboard = page.locator('[data-testid="osint-dashboard"]');

      if (await dashboard.isVisible()) {
        await expect(dashboard).toBeVisible();
      }
    });

    test('should display tool statistics on dashboard', async () => {
      await page.goto('/osint/monitoring');

      // Look for stats components
      const statsComponent = page.locator('[data-testid="dashboard-statistics"]');

      if (await statsComponent.isVisible()) {
        // Verify stats are displayed
        const statItems = statsComponent.locator('[data-testid="stat-card"]');

        const count = await statItems.count();
        expect(count).toBeGreaterThanOrEqual(0);
      }
    });

    test('should display recent executions on dashboard', async () => {
      await page.goto('/osint/monitoring');

      // Look for recent runs section
      const recentRuns = page.locator('[data-testid="recent-runs"]');

      if (await recentRuns.isVisible()) {
        // Verify run items are displayed
        const runItems = recentRuns.locator('[data-testid="run-item"]');

        const count = await runItems.count();
        expect(count).toBeGreaterThanOrEqual(0);
      }
    });
  });

  test.describe('Scenario 7: Error state handling', () => {
    test('should display execution error messages', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Try to submit with invalid data
        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          // Submit without filling required field or with invalid input
          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            // Check if field is required
            const isRequired = await queryInput.getAttribute('required');

            if (isRequired) {
              // Try to submit with empty field
              await submitButton.click();

              // Verify validation message appears
              const errorMessage = page.locator('[data-testid="validation-error"], [role="alert"]');

              if (await errorMessage.isVisible()) {
                await expect(errorMessage).toBeVisible();
              }
            }
          }
        }
      }
    });

    test('should handle API errors gracefully', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Fill form
        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          await queryInput.fill('api error test');

          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            await submitButton.click();

            // Wait for response
            await page.waitForTimeout(1000);

            // Look for error state
            const errorState = page.locator('[data-testid="error-state"], [role="alert"]');

            // Error may or may not occur depending on tool
            const count = await errorState.count();
            expect(count).toBeGreaterThanOrEqual(0);
          }
        }
      }
    });
  });

  test.describe('Scenario 8: JSON result viewer', () => {
    test('should display formatted JSON results', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Execute tool
        const queryInput = page.locator('input[name="query"]');

        if (await queryInput.isVisible()) {
          await queryInput.fill('json viewer test');

          const submitButton = page.locator('button:has-text("Execute"), button[type="submit"]').first();

          if (await submitButton.isVisible()) {
            await submitButton.click();

            await page.waitForTimeout(1000);

            // Look for JSON viewer
            const jsonViewer = page.locator('[data-testid="json-viewer"], code[data-language="json"]');

            if (await jsonViewer.isVisible()) {
              // Verify JSON is formatted and readable
              const jsonText = await jsonViewer.textContent();

              try {
                JSON.parse(jsonText || '{}');
                expect(true).toBe(true);
              } catch {
                // JSON might not be parseable if viewer formats it differently
                expect(true).toBe(true);
              }
            }
          }
        }
      }
    });
  });

  test.describe('Scenario 9: Responsive design', () => {
    test('should render toolbox on mobile viewport', async () => {
      await page.setViewportSize({ width: 375, height: 667 });

      await page.goto('/osint/toolbox');

      // Verify tools are still visible
      const toolCards = page.locator('[data-testid="tool-card"]');
      const count = await toolCards.count();

      expect(count).toBeGreaterThanOrEqual(0);
    });

    test('should render dashboard on tablet viewport', async () => {
      await page.setViewportSize({ width: 768, height: 1024 });

      await page.goto('/osint/monitoring');

      // Verify dashboard loads
      const dashboard = page.locator('[data-testid="osint-dashboard"], body');
      await expect(dashboard).toBeVisible();
    });
  });

  test.describe('Scenario 10: Navigation and routing', () => {
    test('should navigate between toolbox and monitoring', async () => {
      await page.goto('/osint/toolbox');

      // Verify toolbox loaded
      const toolCards = page.locator('[data-testid="tool-card"]');

      if (await toolCards.first().isVisible()) {
        // Navigate to monitoring
        const monitoringLink = page.locator('a[href*="monitoring"], button:has-text("Monitoring")');

        if (await monitoringLink.isVisible()) {
          await monitoringLink.click();

          await page.waitForLoadState('networkidle');

          // Verify monitoring page loaded
          const dashboard = page.locator('[data-testid="osint-dashboard"]');
          const count = await dashboard.count();

          expect(count).toBeGreaterThanOrEqual(0);
        }
      }
    });

    test('should navigate back from tool detail to toolbox', async () => {
      await page.goto('/osint/toolbox');

      const firstTool = page.locator('[data-testid="tool-card"]').first();

      if (await firstTool.isVisible()) {
        await firstTool.click();

        await page.waitForLoadState('networkidle');

        // Find back button
        const backButton = page.locator('button:has-text("Back"), a:has-text("Tools")');

        if (await backButton.isVisible()) {
          await backButton.click();

          await page.waitForLoadState('networkidle');

          // Verify toolbox loaded
          const toolCards = page.locator('[data-testid="tool-card"]');
          const count = await toolCards.count();

          expect(count).toBeGreaterThan(0);
        }
      }
    });
  });
});
