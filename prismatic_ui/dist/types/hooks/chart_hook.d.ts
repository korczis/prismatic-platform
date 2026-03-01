export default ChartHook;
declare namespace ChartHook {
    function mounted(): void;
    function updated(): void;
    function destroyed(): void;
    function initChart(): void;
    function getChartConfig(): any;
    function enhanceConfig(config: any): any;
    function enhanceScales(scales: any): {};
    function setupEventHandlers(): void;
    function setupResizeObserver(): void;
    function queueUpdate(updateFn: any): void;
    function processUpdateQueue(): Promise<void>;
    function updateChart(data: any, labels: any, datasets: any): void;
    function refreshChart(): void;
    function updateChartConfig(newConfig: any): void;
    function configChanged(newConfig: any): boolean;
    function exportChart(format?: string): void;
    function toggleDatasetVisibility(datasetIndex: any): void;
    function updateRealtimeIndicator(): void;
    function showErrorState(): void;
    function cleanup(): void;
}
