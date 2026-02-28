/**
 * PrismaticUI JavaScript Hooks
 *
 * This module exports all JavaScript hooks required for PrismaticUI components
 * to work with Phoenix LiveView.
 *
 * Usage:
 *
 *   import {ChartHook, ModalHook, ToastHook} from "prismatic-ui"
 *
 *   let liveSocket = new LiveSocket("/live", Socket, {
 *     hooks: {
 *       Chart: ChartHook,
 *       Modal: ModalHook,
 *       Toast: ToastHook
 *     }
 *   })
 */

import ChartHook from './hooks/chart_hook.js';
import ModalHook from './hooks/modal_hook.js';
import ToastHook from './hooks/toast_hook.js';
import TableHook from './hooks/table_hook.js';
import ProgressHook from './hooks/progress_hook.js';

export {
  ChartHook,
  ModalHook,
  ToastHook,
  TableHook,
  ProgressHook
};

// Default export with all hooks
export default {
  Chart: ChartHook,
  Modal: ModalHook,
  Toast: ToastHook,
  Table: TableHook,
  Progress: ProgressHook
};