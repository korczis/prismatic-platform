/**
 * Table Hook for Phoenix LiveView integration
 *
 * This hook manages advanced table interactions including sorting,
 * filtering, selection, and bulk operations.
 *
 * Features:
 * - Column sorting with visual indicators
 * - Row selection (single/multiple)
 * - Bulk operations on selected rows
 * - Search and filtering
 * - Pagination controls
 * - Export functionality
 * - Responsive behavior
 *
 * Events handled:
 * - sort_table: Sort table by column
 * - select_row: Select/deselect row
 * - select_all: Select/deselect all rows
 * - filter_table: Apply filters
 * - export_table: Export table data
 */

const TableHook = {
  mounted() {
    this.selectedRows = new Set();
    this.sortState = { column: null, direction: null };
    this.filters = new Map();

    this.setupEventHandlers();
    this.initializeTable();
    this.setupKeyboardNavigation();
  },

  updated() {
    this.updateSortIndicators();
    this.updateSelectionState();
    this.updateRowCount();
  },

  destroyed() {
    this.cleanup();
  },

  // Setup Phoenix LiveView event handlers
  setupEventHandlers() {
    this.handleEvent("sort_table", (params) => {
      this.sortTable(params);
    });

    this.handleEvent("select_rows", (params) => {
      this.selectRows(params.row_ids);
    });

    this.handleEvent("clear_selection", () => {
      this.clearSelection();
    });

    this.handleEvent("filter_table", (params) => {
      this.filterTable(params);
    });

    this.handleEvent("export_table", (params) => {
      this.exportTable(params);
    });

    this.handleEvent("refresh_table", () => {
      this.refreshTable();
    });
  },

  // Initialize table interactions
  initializeTable() {
    this.setupColumnSorting();
    this.setupRowSelection();
    this.setupSearch();
    this.setupBulkActions();
    this.updateRowCount();
  },

  // Setup column sorting
  setupColumnSorting() {
    const headers = this.el.querySelectorAll('[data-sortable]');
    headers.forEach(header => {
      header.style.cursor = 'pointer';
      header.addEventListener('click', () => {
        const column = header.dataset.sortable;
        const currentDirection = header.dataset.sortDirection;
        const newDirection = this.getNextSortDirection(currentDirection);

        this.sortTable({ column, direction: newDirection });
      });
    });
  },

  // Setup row selection
  setupRowSelection() {
    // Row checkboxes
    const rowCheckboxes = this.el.querySelectorAll('input[data-row-id]');
    rowCheckboxes.forEach(checkbox => {
      checkbox.addEventListener('change', (event) => {
        const rowId = event.target.dataset.rowId;
        if (event.target.checked) {
          this.selectedRows.add(rowId);
        } else {
          this.selectedRows.delete(rowId);
        }
        this.updateSelectionState();
        this.notifySelectionChange();
      });
    });

    // Select all checkbox
    const selectAllCheckbox = this.el.querySelector('[data-select-all]');
    if (selectAllCheckbox) {
      selectAllCheckbox.addEventListener('change', (event) => {
        const isChecked = event.target.checked;
        this.toggleSelectAll(isChecked);
      });
    }
  },

  // Setup search functionality
  setupSearch() {
    const searchInput = this.el.querySelector('[data-table-search]');
    if (searchInput) {
      let searchTimeout;
      searchInput.addEventListener('input', (event) => {
        clearTimeout(searchTimeout);
        searchTimeout = setTimeout(() => {
          this.filterTable({ search: event.target.value });
        }, 300);
      });
    }
  },

  // Setup bulk actions
  setupBulkActions() {
    const bulkActions = this.el.querySelectorAll('[data-bulk-action]');
    bulkActions.forEach(action => {
      action.addEventListener('click', (event) => {
        const actionType = event.target.dataset.bulkAction;
        const selectedIds = Array.from(this.selectedRows);

        if (selectedIds.length === 0) {
          this.showToast({
            type: 'warning',
            message: 'Please select at least one row'
          });
          return;
        }

        this.pushEvent('bulk_action', {
          action: actionType,
          row_ids: selectedIds
        });
      });
    });
  },

  // Setup keyboard navigation
  setupKeyboardNavigation() {
    this.keydownHandler = (event) => {
      // Ctrl/Cmd + A to select all
      if ((event.ctrlKey || event.metaKey) && event.key === 'a') {
        event.preventDefault();
        this.toggleSelectAll(true);
      }

      // Escape to clear selection
      if (event.key === 'Escape') {
        this.clearSelection();
      }

      // Delete key for bulk delete (if configured)
      if (event.key === 'Delete' && this.selectedRows.size > 0) {
        const deleteAction = this.el.querySelector('[data-bulk-action="delete"]');
        if (deleteAction) {
          deleteAction.click();
        }
      }
    };

    this.el.addEventListener('keydown', this.keydownHandler);
  },

  // Sort table by column
  sortTable({ column, direction }) {
    // Update sort state
    this.sortState = { column, direction };

    // Update UI indicators
    this.updateSortIndicators();

    // Push event to LiveView
    this.pushEvent('sort_table', {
      column: column,
      direction: direction
    });
  },

  // Get next sort direction
  getNextSortDirection(current) {
    switch (current) {
      case 'asc': return 'desc';
      case 'desc': return null;
      default: return 'asc';
    }
  },

  // Update sort indicators in headers
  updateSortIndicators() {
    const headers = this.el.querySelectorAll('[data-sortable]');
    headers.forEach(header => {
      const column = header.dataset.sortable;
      const indicator = header.querySelector('.sort-indicator') ||
                       this.createSortIndicator();

      if (!header.querySelector('.sort-indicator')) {
        header.appendChild(indicator);
      }

      // Update indicator based on current sort state
      if (this.sortState.column === column) {
        header.dataset.sortDirection = this.sortState.direction;
        this.updateSortIndicatorIcon(indicator, this.sortState.direction);
      } else {
        header.removeAttribute('data-sort-direction');
        this.updateSortIndicatorIcon(indicator, null);
      }
    });
  },

  // Create sort indicator element
  createSortIndicator() {
    const indicator = document.createElement('span');
    indicator.className = 'sort-indicator ml-2 inline-flex items-center';
    return indicator;
  },

  // Update sort indicator icon
  updateSortIndicatorIcon(indicator, direction) {
    let icon;
    switch (direction) {
      case 'asc':
        icon = `<svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7"></path>
                </svg>`;
        break;
      case 'desc':
        icon = `<svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"></path>
                </svg>`;
        break;
      default:
        icon = `<svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 9l4-4 4 4m0 6l-4 4-4-4"></path>
                </svg>`;
    }
    indicator.innerHTML = icon;
  },

  // Select specific rows
  selectRows(rowIds) {
    rowIds.forEach(id => this.selectedRows.add(String(id)));
    this.updateSelectionState();
    this.notifySelectionChange();
  },

  // Toggle select all rows
  toggleSelectAll(selectAll) {
    const rowCheckboxes = this.el.querySelectorAll('input[data-row-id]');

    if (selectAll) {
      rowCheckboxes.forEach(checkbox => {
        checkbox.checked = true;
        this.selectedRows.add(checkbox.dataset.rowId);
      });
    } else {
      rowCheckboxes.forEach(checkbox => {
        checkbox.checked = false;
        this.selectedRows.delete(checkbox.dataset.rowId);
      });
    }

    this.updateSelectionState();
    this.notifySelectionChange();
  },

  // Clear selection
  clearSelection() {
    this.selectedRows.clear();
    const checkboxes = this.el.querySelectorAll('input[type="checkbox"]');
    checkboxes.forEach(checkbox => {
      checkbox.checked = false;
    });
    this.updateSelectionState();
    this.notifySelectionChange();
  },

  // Update selection state indicators
  updateSelectionState() {
    const selectAllCheckbox = this.el.querySelector('[data-select-all]');
    const selectedCount = this.selectedRows.size;
    const totalRows = this.el.querySelectorAll('input[data-row-id]').length;

    if (selectAllCheckbox) {
      selectAllCheckbox.checked = selectedCount === totalRows && totalRows > 0;
      selectAllCheckbox.indeterminate = selectedCount > 0 && selectedCount < totalRows;
    }

    // Update bulk actions visibility
    const bulkActionsContainer = this.el.querySelector('[data-bulk-actions]');
    if (bulkActionsContainer) {
      bulkActionsContainer.style.display = selectedCount > 0 ? 'block' : 'none';
    }

    // Update selection counter
    const selectionCounter = this.el.querySelector('[data-selection-count]');
    if (selectionCounter) {
      selectionCounter.textContent = `${selectedCount} selected`;
    }
  },

  // Filter table
  filterTable(filters) {
    Object.entries(filters).forEach(([key, value]) => {
      this.filters.set(key, value);
    });

    this.pushEvent('filter_table', Object.fromEntries(this.filters));
  },

  // Export table data
  exportTable({ format = 'csv', filename = 'export' }) {
    const selectedIds = Array.from(this.selectedRows);

    this.pushEvent('export_table', {
      format: format,
      filename: filename,
      selected_rows: selectedIds.length > 0 ? selectedIds : null
    });
  },

  // Refresh table data
  refreshTable() {
    this.pushEvent('refresh_table');
  },

  // Update row count display
  updateRowCount() {
    const totalRows = this.el.querySelectorAll('tbody tr').length;
    const countDisplay = this.el.querySelector('[data-row-count]');

    if (countDisplay) {
      countDisplay.textContent = `${totalRows} rows`;
    }
  },

  // Notify selection change to LiveView
  notifySelectionChange() {
    const selectedIds = Array.from(this.selectedRows);
    this.pushEvent('selection_changed', {
      selected_rows: selectedIds,
      count: selectedIds.length
    });
  },

  // Show toast notification
  showToast({ type, message, duration = 3000 }) {
    // This would typically push an event to show toast
    this.pushEvent('show_toast', { type, message, duration });
  },

  // Cleanup on destroy
  cleanup() {
    if (this.keydownHandler) {
      this.el.removeEventListener('keydown', this.keydownHandler);
    }
  }
};

export default TableHook;