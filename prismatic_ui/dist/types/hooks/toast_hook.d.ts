export default ToastHook;
declare namespace ToastHook {
    function mounted(): void;
    function destroyed(): void;
    function setupEventHandlers(): void;
    function showToast(params: any): any;
    function hideToast(toastId: any): void;
    function clearAllToasts(): void;
    function createToastElement({ id, type, title, message, actions, dismissible }: {
        id: any;
        type: any;
        title: any;
        message: any;
        actions: any;
        dismissible: any;
    }): HTMLDivElement;
    function getToastClasses(type: any): string;
    function getToastIcon(type: any): any;
    function getDismissIcon(): string;
    function applyShowAnimation(element: any): void;
    function applyHideAnimation(element: any, callback: any): void;
    function dispatchToastEvent(eventName: any, detail?: {}): void;
}
