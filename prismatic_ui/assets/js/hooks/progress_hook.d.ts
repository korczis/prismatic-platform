export default ProgressHook;
declare namespace ProgressHook {
    function mounted(): void;
    function updated(): void;
    function destroyed(): void;
    function initializeProgress(): void;
    function setupEventHandlers(): void;
    function updateProgress({ value, message, duration }: {
        value: any;
        message: any;
        duration?: number | undefined;
    }): void;
    function animateProgress(duration: any): void;
    function setProgressState(state: any, message: any): void;
    function startProgress({ message, indeterminate }: {
        message?: string | undefined;
        indeterminate?: boolean | undefined;
    }): void;
    function resetProgress(): void;
    function completeProgress(message?: string): void;
    function updateProgressDisplay(): void;
    function updateCircularProgress(progress: any): void;
    function updateStepProgress(progress: any): void;
    function updateProgressStateClasses(): void;
    function updateProgressStateIcon(): void;
    function updateProgressText(message: any): void;
    function startIndeterminateAnimation(): void;
    function stopIndeterminateAnimation(): void;
    function hideProgress(): void;
    function showProgress(): void;
    function getLoadingIcon(): string;
    function getSuccessIcon(): string;
    function getErrorIcon(): string;
    function getCompleteIcon(): string;
    function dispatchProgressEvent(eventName: any, detail?: {}): void;
    function cleanup(): void;
}
