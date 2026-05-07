/**
 * Advanced Table System for Prismatic Labs
 *
 * Comprehensive table functionality with:
 * - Column resizing and reordering
 * - Virtual scrolling for large datasets (10K+ rows)
 * - Inline editing capabilities
 * - Advanced sorting and filtering
 * - Export functionality (CSV, Excel, PDF)
 * - Column customization and presets
 * - Real-time collaboration
 * - Data validation and error highlighting
 * - Keyboard shortcuts and accessibility
 * - Mobile-responsive design
 * - Integration with OSINT toolbox data
 */

export class AdvancedTableSystem {
  constructor(container, options = {}) {
    this.container = container;
    this.options = {
      virtualScrolling: true,
      virtualRowHeight: 48,
      virtualBufferSize: 10,
      enableResize: true,
      enableReorder: true,
      enableInlineEdit: true,
      enableFiltering: true,
      enableSorting: true,
      enableExport: true,
      enableCollaboration: false,
      enableKeyboardShortcuts: true,
      mobileBreakpoint: 768,
      maxRows: 50000,
      ...options
    };

    this.data = [];
    this.filteredData = [];
    this.sortedData = [];
    this.columns = [];
    this.state = {
      currentPage: 0,
      pageSize: 50,
      sortColumn: null,
      sortDirection: 'asc',
      filters: {},
      selectedRows: new Set(),
      editingCell: null,
      scrollTop: 0,
      visibleRange: { start: 0, end: 0 },
      isLoading: false,
      errors: {},
      collaborators: []
    };

    this.init();
  }

  init() {
    this.createDOM();
    this.setupEventListeners();
    this.setupKeyboardShortcuts();
    this.setupVirtualScrolling();
    this.setupCollaboration();
    this.render();
  }

  createDOM() {
    // Create main container structure
    const mainDiv = document.createElement('div');
    mainDiv.className = 'advanced-table-container';
    mainDiv.setAttribute('role', 'application');
    mainDiv.setAttribute('aria-label', 'Advanced Data Table');

    // Create controls section
    const controlsDiv = this.createTableControls();
    mainDiv.appendChild(controlsDiv);

    // Create table wrapper
    const wrapperDiv = this.createTableWrapper();
    mainDiv.appendChild(wrapperDiv);

    // Create footer
    const footerDiv = this.createTableFooter();
    mainDiv.appendChild(footerDiv);

    // Create modals and overlays
    const columnsModal = this.createColumnsModal();
    const shortcutsHelp = this.createShortcutsHelp();

    mainDiv.appendChild(columnsModal);
    mainDiv.appendChild(shortcutsHelp);

    // Clear and append to container
    this.container.innerHTML = '';
    this.container.appendChild(mainDiv);

    // Cache DOM elements
    this.cacheElements();
  }

  createTableControls() {
    const controlsDiv = document.createElement('div');
    controlsDiv.className = 'table-controls bg-gray-800 border border-gray-700 rounded-t-lg p-4';

    const topRow = document.createElement('div');
    topRow.className = 'flex flex-wrap items-center justify-between gap-4';

    // Left side controls
    const leftControls = document.createElement('div');
    leftControls.className = 'flex items-center space-x-4';

    // Search input
    const searchContainer = document.createElement('div');
    searchContainer.className = 'relative';

    const searchInput = document.createElement('input');
    searchInput.type = 'text';
    searchInput.placeholder = 'Search all columns...';
    searchInput.className = 'table-search bg-gray-700 border border-gray-600 text-white rounded-lg px-4 py-2 pl-10 w-64 focus:ring-2 focus:ring-blue-500';
    searchInput.setAttribute('aria-label', 'Search table data');

    const searchIcon = this.createSVGIcon('M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z', 'absolute left-3 top-3 w-4 h-4 text-gray-400');

    searchContainer.appendChild(searchIcon);
    searchContainer.appendChild(searchInput);

    // View mode toggle
    const viewModeGroup = this.createViewModeButtons();

    leftControls.appendChild(searchContainer);
    leftControls.appendChild(viewModeGroup);

    // Right side controls
    const rightControls = document.createElement('div');
    rightControls.className = 'flex items-center space-x-2';

    // Row count info
    const rowInfo = document.createElement('span');
    rowInfo.className = 'table-info text-sm text-gray-400';

    const visibleCount = document.createElement('span');
    visibleCount.className = 'visible-count';
    visibleCount.textContent = '0';

    const totalCount = document.createElement('span');
    totalCount.className = 'total-count';
    totalCount.textContent = '0';

    rowInfo.appendChild(visibleCount);
    rowInfo.appendChild(document.createTextNode(' of '));
    rowInfo.appendChild(totalCount);
    rowInfo.appendChild(document.createTextNode(' rows'));

    // Export dropdown
    const exportDropdown = this.createExportDropdown();

    // Column customization button
    const columnsBtn = document.createElement('button');
    columnsBtn.className = 'columns-btn btn btn-secondary';
    columnsBtn.title = 'Customize Columns';
    columnsBtn.appendChild(this.createSVGIcon('M4 6h16M4 10h16M4 14h16M4 18h16', 'w-4 h-4'));

    // Settings button
    const settingsBtn = document.createElement('button');
    settingsBtn.className = 'settings-btn btn btn-secondary';
    settingsBtn.title = 'Table Settings';
    settingsBtn.appendChild(this.createSVGIcon('M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065zM15 12a3 3 0 11-6 0 3 3 0 016 0z', 'w-4 h-4'));

    rightControls.appendChild(rowInfo);
    rightControls.appendChild(exportDropdown);
    rightControls.appendChild(columnsBtn);
    rightControls.appendChild(settingsBtn);

    topRow.appendChild(leftControls);
    topRow.appendChild(rightControls);

    controlsDiv.appendChild(topRow);

    // Advanced filters row (initially hidden)
    const filtersRow = this.createAdvancedFiltersRow();
    controlsDiv.appendChild(filtersRow);

    return controlsDiv;
  }

  createTableWrapper() {
    const wrapperDiv = document.createElement('div');
    wrapperDiv.className = 'table-wrapper relative bg-gray-900 border-x border-gray-700';
    wrapperDiv.style.height = '600px';
    wrapperDiv.style.overflow = 'auto';

    // Create table
    const table = document.createElement('table');
    table.className = 'advanced-table w-full border-collapse';
    table.setAttribute('role', 'table');

    const thead = document.createElement('thead');
    thead.className = 'table-header sticky top-0 bg-gray-800 z-10 border-b border-gray-700';

    const tbody = document.createElement('tbody');
    tbody.className = 'table-body';

    table.appendChild(thead);
    table.appendChild(tbody);

    // Virtual scrolling spacer
    const virtualSpacer = document.createElement('div');
    virtualSpacer.className = 'virtual-spacer';

    // Loading indicator
    const loadingDiv = this.createLoadingIndicator();

    // No data state
    const noDataDiv = this.createNoDataState();

    wrapperDiv.appendChild(table);
    wrapperDiv.appendChild(virtualSpacer);
    wrapperDiv.appendChild(loadingDiv);
    wrapperDiv.appendChild(noDataDiv);

    return wrapperDiv;
  }

  createTableFooter() {
    const footerDiv = document.createElement('div');
    footerDiv.className = 'table-footer bg-gray-800 border border-gray-700 rounded-b-lg p-4';

    const footerContent = document.createElement('div');
    footerContent.className = 'flex items-center justify-between';

    // Pagination
    const paginationDiv = this.createPagination();

    // Page size selector
    const pageSizeDiv = this.createPageSizeSelector();

    // Performance stats
    const statsDiv = this.createPerformanceStats();

    footerContent.appendChild(paginationDiv);
    footerContent.appendChild(pageSizeDiv);
    footerContent.appendChild(statsDiv);

    footerDiv.appendChild(footerContent);

    return footerDiv;
  }

  createViewModeButtons() {
    const group = document.createElement('div');
    group.className = 'btn-group';
    group.setAttribute('role', 'group');
    group.setAttribute('aria-label', 'Table view modes');

    const viewModes = [
      { id: 'table', icon: 'M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z', title: 'Table View' },
      { id: 'grid', icon: 'M5 3a2 2 0 00-2 2v2a2 2 0 002 2h2a2 2 0 002-2V5a2 2 0 00-2-2H5zM5 11a2 2 0 00-2 2v2a2 2 0 002 2h2a2 2 0 002-2v-2a2 2 0 00-2-2H5zM11 5a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2V5zM11 13a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2v-2z', title: 'Grid View' },
      { id: 'chart', icon: 'M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z', title: 'Chart View' }
    ];

    viewModes.forEach((mode, index) => {
      const btn = document.createElement('button');
      btn.className = `view-btn view-${mode.id}${index === 0 ? ' active' : ''}`;
      btn.setAttribute('data-view', mode.id);
      btn.title = mode.title;
      btn.appendChild(this.createSVGIcon(mode.icon, 'w-4 h-4'));
      group.appendChild(btn);
    });

    return group;
  }

  createExportDropdown() {
    const dropdown = document.createElement('div');
    dropdown.className = 'relative export-dropdown';

    const button = document.createElement('button');
    button.className = 'export-btn btn btn-secondary flex items-center space-x-2';
    button.setAttribute('aria-haspopup', 'true');
    button.setAttribute('aria-expanded', 'false');

    button.appendChild(this.createSVGIcon('M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z', 'w-4 h-4'));

    const span = document.createElement('span');
    span.textContent = 'Export';
    button.appendChild(span);

    button.appendChild(this.createSVGIcon('M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z', 'w-4 h-4 ml-1'));

    const menu = document.createElement('div');
    menu.className = 'export-menu absolute right-0 top-full mt-2 w-48 bg-gray-800 border border-gray-700 rounded-lg shadow-lg z-20 hidden';

    const exportOptions = [
      { format: 'csv', icon: '📊', label: 'CSV' },
      { format: 'excel', icon: '📈', label: 'Excel' },
      { format: 'pdf', icon: '📄', label: 'PDF Report' },
      { format: 'json', icon: '⚡', label: 'JSON' }
    ];

    exportOptions.forEach(option => {
      const optionBtn = document.createElement('button');
      optionBtn.className = 'export-option w-full text-left px-4 py-3 hover:bg-gray-700 flex items-center space-x-2';
      optionBtn.setAttribute('data-format', option.format);

      const iconSpan = document.createElement('span');
      iconSpan.textContent = option.icon;

      const labelSpan = document.createElement('span');
      labelSpan.textContent = option.label;

      optionBtn.appendChild(iconSpan);
      optionBtn.appendChild(labelSpan);

      menu.appendChild(optionBtn);
    });

    dropdown.appendChild(button);
    dropdown.appendChild(menu);

    return dropdown;
  }

  createLoadingIndicator() {
    const loadingDiv = document.createElement('div');
    loadingDiv.className = 'loading-indicator absolute inset-0 bg-gray-900 bg-opacity-75 flex items-center justify-center hidden';

    const contentDiv = document.createElement('div');
    contentDiv.className = 'flex items-center space-x-2 text-blue-400';

    const spinner = document.createElement('div');
    spinner.className = 'animate-spin rounded-full h-6 w-6 border-b-2 border-blue-400';

    const text = document.createElement('span');
    text.textContent = 'Loading data...';

    contentDiv.appendChild(spinner);
    contentDiv.appendChild(text);
    loadingDiv.appendChild(contentDiv);

    return loadingDiv;
  }

  createNoDataState() {
    const noDataDiv = document.createElement('div');
    noDataDiv.className = 'no-data-state absolute inset-0 flex flex-col items-center justify-center text-gray-400 hidden';

    const icon = this.createSVGIcon('M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z', 'w-16 h-16 mb-4 text-gray-600');

    const title = document.createElement('p');
    title.className = 'text-lg mb-2';
    title.textContent = 'No Data Available';

    const description = document.createElement('p');
    description.className = 'text-sm';
    description.textContent = 'Try adjusting your filters or import some data to get started.';

    noDataDiv.appendChild(icon);
    noDataDiv.appendChild(title);
    noDataDiv.appendChild(description);

    return noDataDiv;
  }

  createColumnsModal() {
    const modal = document.createElement('div');
    modal.className = 'columns-modal fixed inset-0 bg-black bg-opacity-50 z-50 hidden';

    const content = document.createElement('div');
    content.className = 'modal-content bg-gray-800 rounded-lg shadow-xl max-w-md mx-auto mt-20 border border-gray-700';

    const header = document.createElement('div');
    header.className = 'modal-header p-4 border-b border-gray-700';
    const headerTitle = document.createElement('h3');
    headerTitle.className = 'text-lg font-semibold text-white';
    headerTitle.textContent = 'Customize Columns';
    header.appendChild(headerTitle);

    const body = document.createElement('div');
    body.className = 'modal-body p-4';
    const columnsList = document.createElement('div');
    columnsList.className = 'columns-list space-y-2';
    body.appendChild(columnsList);

    const footer = document.createElement('div');
    footer.className = 'modal-footer p-4 border-t border-gray-700 flex justify-end space-x-2';

    const cancelBtn = document.createElement('button');
    cancelBtn.className = 'btn btn-secondary cancel-columns';
    cancelBtn.textContent = 'Cancel';

    const saveBtn = document.createElement('button');
    saveBtn.className = 'btn btn-primary save-columns';
    saveBtn.textContent = 'Save Changes';

    footer.appendChild(cancelBtn);
    footer.appendChild(saveBtn);

    content.appendChild(header);
    content.appendChild(body);
    content.appendChild(footer);
    modal.appendChild(content);

    return modal;
  }

  createShortcutsHelp() {
    const help = document.createElement('div');
    help.className = 'shortcuts-help fixed bottom-4 right-4 bg-gray-800 border border-gray-700 rounded-lg p-4 text-sm hidden';

    const title = document.createElement('h4');
    title.className = 'font-semibold mb-2 text-white';
    title.textContent = 'Keyboard Shortcuts';

    const shortcutsList = document.createElement('div');
    shortcutsList.className = 'space-y-1 text-gray-300';

    const shortcuts = [
      { key: 'Ctrl+F', action: 'Search' },
      { key: 'Ctrl+E', action: 'Export' },
      { key: 'Ctrl+A', action: 'Select All' },
      { key: 'Enter', action: 'Edit Cell' },
      { key: 'Esc', action: 'Cancel Edit' },
      { key: '?', action: 'Toggle Help' }
    ];

    shortcuts.forEach(shortcut => {
      const shortcutDiv = document.createElement('div');

      const kbd = document.createElement('kbd');
      kbd.className = 'bg-gray-700 px-1 rounded';
      kbd.textContent = shortcut.key;

      shortcutDiv.appendChild(kbd);
      shortcutDiv.appendChild(document.createTextNode(' ' + shortcut.action));

      shortcutsList.appendChild(shortcutDiv);
    });

    help.appendChild(title);
    help.appendChild(shortcutsList);

    return help;
  }

  createSVGIcon(path, className = 'w-4 h-4') {
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('class', className);
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('viewBox', '0 0 24 24');

    const pathElement = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    pathElement.setAttribute('stroke-linecap', 'round');
    pathElement.setAttribute('stroke-linejoin', 'round');
    pathElement.setAttribute('stroke-width', '2');
    pathElement.setAttribute('d', path);

    svg.appendChild(pathElement);
    return svg;
  }

  createPagination() {
    const pagination = document.createElement('div');
    pagination.className = 'pagination flex items-center space-x-2';

    const prevBtn = document.createElement('button');
    prevBtn.className = 'page-btn page-prev btn btn-sm btn-secondary';
    prevBtn.disabled = true;
    prevBtn.appendChild(this.createSVGIcon('M15 19l-7-7 7-7', 'w-4 h-4'));

    const info = document.createElement('span');
    info.className = 'pagination-info text-sm text-gray-400';

    const pageText = document.createTextNode('Page ');
    const currentPageSpan = document.createElement('span');
    currentPageSpan.className = 'current-page';
    currentPageSpan.textContent = '1';
    const ofText = document.createTextNode(' of ');
    const totalPagesSpan = document.createElement('span');
    totalPagesSpan.className = 'total-pages';
    totalPagesSpan.textContent = '1';

    info.appendChild(pageText);
    info.appendChild(currentPageSpan);
    info.appendChild(ofText);
    info.appendChild(totalPagesSpan);

    const nextBtn = document.createElement('button');
    nextBtn.className = 'page-btn page-next btn btn-sm btn-secondary';
    nextBtn.disabled = true;
    nextBtn.appendChild(this.createSVGIcon('M9 5l7 7-7 7', 'w-4 h-4'));

    pagination.appendChild(prevBtn);
    pagination.appendChild(info);
    pagination.appendChild(nextBtn);

    return pagination;
  }

  createPageSizeSelector() {
    const pageSizeDiv = document.createElement('div');
    pageSizeDiv.className = 'page-size flex items-center space-x-2';

    const label = document.createElement('label');
    label.className = 'text-sm text-gray-400';
    label.textContent = 'Rows per page:';

    const select = document.createElement('select');
    select.className = 'page-size-select bg-gray-700 border border-gray-600 text-white rounded px-2 py-1';

    const options = [25, 50, 100, 200, 500];
    options.forEach(value => {
      const option = document.createElement('option');
      option.value = value;
      option.textContent = value;
      if (value === 50) option.selected = true;
      select.appendChild(option);
    });

    pageSizeDiv.appendChild(label);
    pageSizeDiv.appendChild(select);

    return pageSizeDiv;
  }

  createPerformanceStats() {
    const stats = document.createElement('div');
    stats.className = 'performance-stats text-sm text-gray-400';

    const renderTime = document.createElement('span');
    renderTime.className = 'render-time';
    renderTime.textContent = 'Render: 0ms';

    const separator1 = document.createTextNode(' | ');

    const memoryUsage = document.createElement('span');
    memoryUsage.className = 'memory-usage';
    memoryUsage.textContent = 'Memory: 0MB';

    stats.appendChild(renderTime);
    stats.appendChild(separator1);
    stats.appendChild(memoryUsage);

    return stats;
  }

  createAdvancedFiltersRow() {
    const filtersRow = document.createElement('div');
    filtersRow.className = 'advanced-filters mt-4 hidden';

    const filtersContent = document.createElement('div');
    filtersContent.className = 'flex flex-wrap items-center gap-4';

    const dateRangeDiv = document.createElement('div');
    dateRangeDiv.className = 'flex items-center space-x-2';

    const dateLabel = document.createElement('label');
    dateLabel.className = 'text-sm text-gray-400';
    dateLabel.textContent = 'Date Range:';

    const startDate = document.createElement('input');
    startDate.type = 'date';
    startDate.className = 'filter-date-start bg-gray-700 border border-gray-600 text-white rounded px-2 py-1';

    const toText = document.createElement('span');
    toText.className = 'text-gray-400';
    toText.textContent = 'to';

    const endDate = document.createElement('input');
    endDate.type = 'date';
    endDate.className = 'filter-date-end bg-gray-700 border border-gray-600 text-white rounded px-2 py-1';

    dateRangeDiv.appendChild(dateLabel);
    dateRangeDiv.appendChild(startDate);
    dateRangeDiv.appendChild(toText);
    dateRangeDiv.appendChild(endDate);

    const clearBtn = document.createElement('button');
    clearBtn.className = 'btn btn-sm btn-secondary clear-filters';
    clearBtn.textContent = 'Clear All Filters';

    filtersContent.appendChild(dateRangeDiv);
    filtersContent.appendChild(clearBtn);

    filtersRow.appendChild(filtersContent);

    return filtersRow;
  }

  cacheElements() {
    this.elements = {
      tableWrapper: this.container.querySelector('.table-wrapper'),
      table: this.container.querySelector('.advanced-table'),
      thead: this.container.querySelector('.table-header'),
      tbody: this.container.querySelector('.table-body'),
      searchInput: this.container.querySelector('.table-search'),
      exportBtn: this.container.querySelector('.export-btn'),
      exportMenu: this.container.querySelector('.export-menu'),
      columnsBtn: this.container.querySelector('.columns-btn'),
      columnsModal: this.container.querySelector('.columns-modal'),
      loadingIndicator: this.container.querySelector('.loading-indicator'),
      noDataState: this.container.querySelector('.no-data-state'),
      virtualSpacer: this.container.querySelector('.virtual-spacer'),
      visibleCount: this.container.querySelector('.visible-count'),
      totalCount: this.container.querySelector('.total-count'),
      currentPage: this.container.querySelector('.current-page'),
      totalPages: this.container.querySelector('.total-pages'),
      pageSizeSelect: this.container.querySelector('.page-size-select'),
      pageNext: this.container.querySelector('.page-next'),
      pagePrev: this.container.querySelector('.page-prev'),
      viewBtns: this.container.querySelectorAll('.view-btn'),
      renderTime: this.container.querySelector('.render-time'),
      memoryUsage: this.container.querySelector('.memory-usage')
    };
  }

  setupEventListeners() {
    // Search functionality
    this.elements.searchInput.addEventListener('input', this.debounce(this.handleSearch.bind(this), 300));

    // Export functionality
    this.elements.exportBtn.addEventListener('click', this.toggleExportMenu.bind(this));
    this.container.querySelectorAll('.export-option').forEach(option => {
      option.addEventListener('click', this.handleExport.bind(this));
    });

    // View mode switching
    this.elements.viewBtns.forEach(btn => {
      btn.addEventListener('click', this.handleViewChange.bind(this));
    });

    // Column customization
    this.elements.columnsBtn.addEventListener('click', this.showColumnsModal.bind(this));

    // Pagination
    this.elements.pageNext.addEventListener('click', () => this.changePage(1));
    this.elements.pagePrev.addEventListener('click', () => this.changePage(-1));
    this.elements.pageSizeSelect.addEventListener('change', this.handlePageSizeChange.bind(this));

    // Virtual scrolling
    this.elements.tableWrapper.addEventListener('scroll', this.handleScroll.bind(this));

    // Table interactions
    this.elements.table.addEventListener('click', this.handleTableClick.bind(this));
    this.elements.table.addEventListener('dblclick', this.handleTableDoubleClick.bind(this));

    // Global click handler for closing dropdowns
    document.addEventListener('click', this.handleGlobalClick.bind(this));

    // Resize observer for responsive behavior
    if (window.ResizeObserver) {
      this.resizeObserver = new ResizeObserver(this.handleResize.bind(this));
      this.resizeObserver.observe(this.container);
    }
  }

  setupKeyboardShortcuts() {
    if (!this.options.enableKeyboardShortcuts) return;

    document.addEventListener('keydown', (e) => {
      if (!this.isTableFocused()) return;

      const shortcuts = {
        'KeyF': (e) => {
          if (e.ctrlKey || e.metaKey) {
            e.preventDefault();
            this.elements.searchInput.focus();
          }
        },
        'KeyE': (e) => {
          if (e.ctrlKey || e.metaKey) {
            e.preventDefault();
            this.toggleExportMenu();
          }
        },
        'KeyA': (e) => {
          if (e.ctrlKey || e.metaKey) {
            e.preventDefault();
            this.selectAllRows();
          }
        },
        'Enter': () => {
          const focusedCell = document.activeElement.closest('td');
          if (focusedCell) {
            this.startCellEdit(focusedCell);
          }
        },
        'Escape': () => {
          this.cancelCellEdit();
        },
        'Slash': (e) => {
          if (e.shiftKey) {
            e.preventDefault();
            this.toggleShortcutsHelp();
          }
        }
      };

      const handler = shortcuts[e.code];
      if (handler) {
        handler(e);
      }
    });
  }

  setupVirtualScrolling() {
    if (!this.options.virtualScrolling) return;

    this.virtualScrolling = {
      rowHeight: this.options.virtualRowHeight,
      bufferSize: this.options.virtualBufferSize,
      viewportHeight: 0,
      totalHeight: 0,
      scrollTop: 0
    };

    this.updateVirtualScrolling();
  }

  setupCollaboration() {
    if (!this.options.enableCollaboration) return;

    this.collaboration = {
      cursors: new Map(),
      selections: new Map(),
      edits: new Map()
    };
  }

  // Data Management Methods
  setData(data, columns = null) {
    this.data = Array.isArray(data) ? data : [];

    if (columns) {
      this.columns = columns;
    } else if (this.data.length > 0) {
      this.columns = Object.keys(this.data[0]).map(key => ({
        id: key,
        title: this.formatColumnTitle(key),
        type: this.inferColumnType(key, this.data),
        sortable: true,
        filterable: true,
        editable: true,
        width: 'auto',
        visible: true
      }));
    }

    this.applyFiltersAndSort();
    this.render();
  }

  addRows(rows) {
    if (!Array.isArray(rows)) return;
    this.data.push(...rows);
    this.applyFiltersAndSort();
    this.render();
  }

  updateRow(index, rowData) {
    if (index >= 0 && index < this.data.length) {
      this.data[index] = { ...this.data[index], ...rowData };
      this.applyFiltersAndSort();
      this.render();
    }
  }

  deleteRows(indices) {
    const sortedIndices = indices.sort((a, b) => b - a);
    sortedIndices.forEach(index => {
      if (index >= 0 && index < this.data.length) {
        this.data.splice(index, 1);
      }
    });
    this.applyFiltersAndSort();
    this.render();
  }

  // Event Handlers - Placeholder implementations
  handleSearch(e) {
    const query = e.target.value.toLowerCase();
    // Implement global search across all columns
    this.globalSearch(query);
  }

  handleExport(e) {
    const format = e.target.dataset.format || e.target.closest('.export-option').dataset.format;
    this.exportData(format);
  }

  handleViewChange(e) {
    const viewMode = e.target.dataset.view;
    this.switchViewMode(viewMode);
  }

  handleTableClick(e) {
    // Handle table cell selection, sorting, etc.
  }

  handleTableDoubleClick(e) {
    // Handle inline editing
  }

  handleGlobalClick(e) {
    // Document-level capture can deliver Text nodes whose proto chain has no
    // `closest` — guard before calling it.
    if (!(e.target instanceof Element)) return;
    if (!e.target.closest('.export-dropdown')) {
      this.elements.exportMenu.classList.add('hidden');
    }
  }

  handleResize() {
    // Handle responsive behavior
    this.updateVirtualScrolling();
  }

  // Utility Methods
  debounce(func, wait) {
    let timeout;
    return function executedFunction(...args) {
      const later = () => {
        clearTimeout(timeout);
        func(...args);
      };
      clearTimeout(timeout);
      timeout = setTimeout(later, wait);
    };
  }

  formatColumnTitle(key) {
    return key.split('_')
      .map(word => word.charAt(0).toUpperCase() + word.slice(1))
      .join(' ');
  }

  inferColumnType(key, data) {
    const samples = data.slice(0, 100).map(row => row[key]).filter(val => val != null);
    if (samples.length === 0) return 'text';

    if (samples.every(val => !isNaN(parseFloat(val)))) return 'number';
    if (samples.every(val => /^\d{4}-\d{2}-\d{2}/.test(val))) return 'date';
    if (samples.every(val => /^(true|false)$/i.test(val))) return 'boolean';

    return 'text';
  }

  isTableFocused() {
    return this.container.contains(document.activeElement);
  }

  // Core functionality methods (to be implemented)
  applyFiltersAndSort() { /* Implementation */ }
  render() { /* Implementation */ }
  updateVirtualScrolling() { /* Implementation */ }
  toggleExportMenu() { /* Implementation */ }
  showColumnsModal() { /* Implementation */ }
  changePage(direction) { /* Implementation */ }
  handlePageSizeChange() { /* Implementation */ }
  handleScroll() { /* Implementation */ }
  selectAllRows() { /* Implementation */ }
  startCellEdit() { /* Implementation */ }
  cancelCellEdit() { /* Implementation */ }
  toggleShortcutsHelp() { /* Implementation */ }
  globalSearch(query) { /* Implementation */ }
  exportData(format) { /* Implementation */ }
  switchViewMode(mode) { /* Implementation */ }

  // Public API
  refresh() {
    this.render();
  }

  selectAll() {
    this.selectAllRows();
  }

  clearSelection() {
    this.state.selectedRows.clear();
    this.render();
  }

  getSelectedData() {
    const selectedIndices = Array.from(this.state.selectedRows);
    return selectedIndices.map(index => this.getCurrentPageData()[index]);
  }

  addFilter(column, value, operator = 'contains') {
    this.state.filters[column] = { value, operator };
    this.applyFiltersAndSort();
    this.render();
  }

  clearFilters() {
    this.state.filters = {};
    this.applyFiltersAndSort();
    this.render();
  }
}

export default AdvancedTableSystem;