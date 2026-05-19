// Prismatic Visual Runtime — WidgetBus
//
// Shared utilities for Prismatic widget hooks. Reads the LiveView-served
// `data-payload` (JSON) and `data-kind` attributes off each widget root,
// safely parses payloads, and provides a small pushEvent wrapper that
// routes user interactions back to PrismaticUiRuntimeLive.
//
// This module owns NO business state. Hooks call its helpers; the
// LiveView remains the single source of truth.
//
// To wire a new hook into Phoenix LiveView's hooks map, see
// `apps/prismatic_web/assets/js/app.js` (Hooks object).

export function parsePayload(el) {
  const raw = el && el.dataset && el.dataset.payload;
  if (!raw) return null;

  try {
    return JSON.parse(raw);
  } catch (err) {
    console.warn("[prismatic] payload parse error", err, raw);
    return null;
  }
}

export function widgetId(el) {
  return (el && el.dataset && el.dataset.widgetId) || null;
}

export function widgetKind(el) {
  return (el && el.dataset && el.dataset.kind) || null;
}

export function pushInteraction(hook, eventType, payload = {}) {
  if (!hook || typeof hook.pushEvent !== "function") return;
  hook.pushEvent(eventType, {
    "widget-id": widgetId(hook.el),
    payload,
  });
}

export function renderPlaceholder(el, message) {
  if (!el) return;
  const existing = el.querySelector("[data-prismatic-placeholder]");
  if (existing) {
    existing.textContent = message;
    return;
  }
  const div = document.createElement("div");
  div.setAttribute("data-prismatic-placeholder", "true");
  div.className =
    "absolute inset-0 flex items-center justify-center text-[11px] font-mono uppercase tracking-[0.22em] text-slate-500 pointer-events-none";
  div.textContent = message;
  el.appendChild(div);
}

export function clearPlaceholder(el) {
  if (!el) return;
  const existing = el.querySelector("[data-prismatic-placeholder]");
  if (existing) existing.remove();
}
