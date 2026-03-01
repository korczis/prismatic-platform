export default TableHook;
declare namespace TableHook {
    function mounted(): void;
    function updated(): void;
    function destroyed(): void;
    function setupEventHandlers(): void;
    function initializeTable(): void;
    function setupColumnSorting(): void;
    function setupRowSelection(): void;
    function setupSearch(): void;
    function setupBulkActions(): void;
    function setupKeyboardNavigation(): void;
    function sortTable({ column, direction }: {
        column: any;
        direction: any;
    }): void;
    function getNextSortDirection(current: any): "desc" | "asc" | null;
    function updateSortIndicators(): void;
    function createSortIndicator(): HTMLSpanElement;
    function updateSortIndicatorIcon(indicator: any, direction: any): void;
    function selectRows(rowIds: any): void;
    function toggleSelectAll(selectAll: any): void;
    function clearSelection(): void;
    function updateSelectionState(): void;
    function filterTable(filters: any): void;
    function exportTable({ format, filename }: {
        format?: string | undefined;
        filename?: string | undefined;
    }): void;
    function refreshTable(): void;
    function updateRowCount(): void;
    function notifySelectionChange(): void;
    function showToast({ type, message, duration }: {
        type: any;
        message: any;
        duration?: number | undefined;
    }): void;
    function cleanup(): void;
}
