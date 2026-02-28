/**
 * Phoenix LiveView Hook for Real-time State Synchronization
 *
 * This hook provides client-side real-time state synchronization with:
 * - WebSocket connection management
 * - Delta-based state updates
 * - Conflict resolution UI
 * - Offline/online state handling
 * - Performance optimization
 *
 * Usage:
 *
 * Add to your LiveView hooks:
 * ```javascript
 * import RealtimeSyncHook from "./realtime_sync_hook.js"
 *
 * let liveSocket = new LiveSocket("/live", Socket, {
 *   hooks: { RealtimeStateSync: RealtimeSyncHook }
 * })
 * ```
 *
 * HTML element with hook:
 * ```html
 * <div phx-hook="RealtimeStateSync"
 *      data-scope="investigation"
 *      data-key="case_123"
 *      data-debounce="250">
 * ```
 */

import { Socket } from "phoenix"

const RealtimeSyncHook = {
  mounted() {
    this.scope = this.el.dataset.scope
    this.key = this.el.dataset.key
    this.debounce = parseInt(this.el.dataset.debounce) || 250
    this.optimistic = this.el.dataset.optimistic === "true"

    this.state = {}
    this.version = 0
    this.pendingUpdates = new Map()
    this.debounceTimer = null
    this.reconnectAttempts = 0
    this.maxReconnectAttempts = 5
    this.reconnectDelay = 1000

    this.initializeWebSocket()
    this.setupEventListeners()
    this.updateConnectionIndicator('connecting')

    console.debug('[RealtimeSync] Hook mounted', {
      scope: this.scope,
      key: this.key
    })
  },

  destroyed() {
    this.cleanup()
    console.debug('[RealtimeSync] Hook destroyed')
  },

  /**
   * Initialize WebSocket connection for real-time sync
   */
  initializeWebSocket() {
    // Get auth token from meta tag or window
    const token = document.querySelector("meta[name='csrf-token']")?.getAttribute("content") ||
                  window.userToken

    this.socket = new Socket("/socket", {
      params: { token: token },
      logger: (kind, msg, data) => {
        if (kind === "push" || kind === "receive") {
          console.debug(`[RealtimeSync] WS ${kind}:`, msg, data)
        }
      }
    })

    this.socket.onError(() => {
      console.warn('[RealtimeSync] WebSocket error')
      this.updateConnectionIndicator('error')
      this.scheduleReconnect()
    })

    this.socket.onClose(() => {
      console.info('[RealtimeSync] WebSocket closed')
      this.updateConnectionIndicator('disconnected')
      this.scheduleReconnect()
    })

    this.socket.connect()
    this.initializeChannel()
  },

  /**
   * Initialize the sync channel for this component
   */
  initializeChannel() {
    const topic = `sync:${this.scope}:${this.key}`

    this.channel = this.socket.channel(topic, {
      client_capabilities: ["state_sync", "delta_updates", "conflict_resolution"],
      preferred_delta_size: 1024,
      sync_mode: "delta"
    })

    // Handle successful join
    this.channel.join()
      .receive("ok", (response) => {
        console.debug('[RealtimeSync] Channel joined', response)
        this.handleInitialState(response)
        this.updateConnectionIndicator('connected')
        this.reconnectAttempts = 0
      })
      .receive("error", (error) => {
        console.error('[RealtimeSync] Join failed', error)
        this.updateConnectionIndicator('error')
        this.scheduleReconnect()
      })

    // Set up message handlers
    this.setupChannelHandlers()
  },

  /**
   * Set up channel message handlers
   */
  setupChannelHandlers() {
    // Handle state updates with deltas
    this.channel.on("state_updated", (payload) => {
      this.handleStateUpdate(payload)
    })

    // Handle conflicts
    this.channel.on("state_conflict", (payload) => {
      this.handleStateConflict(payload)
    })

    // Handle full state updates
    this.channel.on("full_state", (payload) => {
      this.handleFullState(payload)
    })

    // Handle heartbeat pings
    this.channel.on("heartbeat_ping", (payload) => {
      this.handleHeartbeatPing(payload)
    })

    // Handle presence changes
    this.channel.on("presence_diff", (payload) => {
      this.handlePresenceDiff(payload)
    })

    // Handle conflict resolution results
    this.channel.on("conflict_resolved", (payload) => {
      this.handleConflictResolved(payload)
    })
  },

  /**
   * Set up DOM event listeners for state changes
   */
  setupEventListeners() {
    // Listen for form input changes
    this.el.addEventListener('input', (e) => {
      if (e.target.matches('[data-sync-path]')) {
        const path = e.target.dataset.syncPath
        const value = this.getInputValue(e.target)
        this.queueStateUpdate(path, value)
      }
    })

    // Listen for custom state change events
    this.el.addEventListener('phx:state-change', (e) => {
      const { path, value } = e.detail
      this.queueStateUpdate(path, value)
    })

    // Listen for manual conflict resolution
    this.el.addEventListener('phx:resolve-conflict', (e) => {
      const { strategy, field, value } = e.detail
      this.resolveConflict(strategy, field, value)
    })

    // Handle online/offline events
    window.addEventListener('online', () => {
      console.debug('[RealtimeSync] Back online, reconnecting...')
      this.reconnect()
    })

    window.addEventListener('offline', () => {
      console.debug('[RealtimeSync] Gone offline')
      this.updateConnectionIndicator('disconnected')
    })
  },

  /**
   * Handle initial state received on channel join
   */
  handleInitialState(response) {
    this.state = response.data || {}
    this.version = response.version || 0
    this.updateLocalState(this.state)

    // Notify LiveView of initial state
    this.pushEvent("initial_state_loaded", {
      state: this.state,
      version: this.version
    })
  },

  /**
   * Handle incoming state updates with deltas
   */
  handleStateUpdate(payload) {
    const { delta, version, timestamp } = payload

    console.debug('[RealtimeSync] Received state update', {
      version,
      operations: delta?.operations?.length || 0
    })

    try {
      // Apply delta to current state
      const newState = this.applyDelta(this.state, delta)
      this.state = newState
      this.version = version

      // Update DOM optimistically
      this.updateLocalState(newState)

      // Clear any pending updates that are now confirmed
      this.clearConfirmedUpdates(delta)

      // Update performance metrics
      this.updateMetrics('update_received', { latency: Date.now() - new Date(timestamp).getTime() })

      // Notify LiveView of state change
      this.pushEvent("state_updated", {
        state: newState,
        version: version,
        delta: delta
      })

    } catch (error) {
      console.error('[RealtimeSync] Failed to apply delta', error, delta)
      this.requestFullState()
    }
  },

  /**
   * Handle state conflicts requiring resolution
   */
  handleStateConflict(payload) {
    const { conflicts, resolution_strategies } = payload

    console.warn('[RealtimeSync] State conflicts detected', conflicts)

    // Show conflict resolution UI
    this.showConflictResolutionUI(conflicts, resolution_strategies)

    // Notify LiveView
    this.pushEvent("conflicts_detected", {
      conflicts: conflicts,
      strategies: resolution_strategies
    })
  },

  /**
   * Handle full state updates (fallback or resync)
   */
  handleFullState(payload) {
    console.debug('[RealtimeSync] Received full state', payload.version)

    this.state = payload.data || {}
    this.version = payload.version || 0

    // Update entire state
    this.updateLocalState(this.state)

    // Clear all pending updates
    this.pendingUpdates.clear()

    // Notify LiveView
    this.pushEvent("full_state_received", {
      state: this.state,
      version: this.version
    })
  },

  /**
   * Handle heartbeat pings from server
   */
  handleHeartbeatPing(payload) {
    // Respond with pong including original timestamp
    this.channel.push("heartbeat_pong", {
      timestamp: payload.timestamp,
      client_timestamp: Date.now()
    })
  },

  /**
   * Handle presence changes (user join/leave)
   */
  handlePresenceDiff(payload) {
    console.debug('[RealtimeSync] Presence diff', payload)

    // Update presence indicator
    this.updatePresenceIndicator(payload)

    // Notify LiveView
    this.pushEvent("presence_changed", payload)
  },

  /**
   * Handle conflict resolution results
   */
  handleConflictResolved(payload) {
    console.debug('[RealtimeSync] Conflict resolved', payload)

    // Hide conflict UI
    this.hideConflictResolutionUI()

    // Notify LiveView
    this.pushEvent("conflict_resolved", payload)
  },

  /**
   * Queue a state update with debouncing
   */
  queueStateUpdate(path, value) {
    // Apply optimistic update if enabled
    if (this.optimistic) {
      this.applyOptimisticUpdate(path, value)
    }

    // Queue the update
    this.pendingUpdates.set(path, value)

    // Clear existing timer
    if (this.debounceTimer) {
      clearTimeout(this.debounceTimer)
    }

    // Set new timer
    this.debounceTimer = setTimeout(() => {
      this.sendPendingUpdates()
    }, this.debounce)
  },

  /**
   * Send all pending updates to server
   */
  sendPendingUpdates() {
    if (this.pendingUpdates.size === 0) return

    const updates = {}
    for (const [path, value] of this.pendingUpdates) {
      updates[path] = value
    }

    console.debug('[RealtimeSync] Sending updates', updates)

    this.channel.push("update_state", {
      updates: updates,
      expected_version: this.version,
      timestamp: Date.now()
    })
      .receive("ok", (response) => {
        console.debug('[RealtimeSync] Update confirmed', response)
        this.version = response.version
        this.clearOptimisticUpdates()
        this.updateMetrics('update_sent')
      })
      .receive("error", (error) => {
        console.error('[RealtimeSync] Update failed', error)

        if (error.type === 'conflict') {
          this.handleStateConflict(error)
        } else {
          this.revertOptimisticUpdates()
        }
      })

    this.pendingUpdates.clear()
  },

  /**
   * Apply delta operations to current state
   */
  applyDelta(state, delta) {
    if (!delta || !delta.operations) return state

    let newState = JSON.parse(JSON.stringify(state))

    for (const operation of delta.operations) {
      newState = this.applyOperation(newState, operation)
    }

    return newState
  },

  /**
   * Apply a single delta operation
   */
  applyOperation(state, operation) {
    const { op, path, value } = operation

    switch (op) {
      case 'set':
        return this.setNestedValue(state, path, value)

      case 'unset':
        return this.deleteNestedValue(state, path)

      case 'array_insert':
        return this.arrayInsert(state, path, value)

      case 'array_delete':
        return this.arrayDelete(state, path)

      default:
        console.warn('[RealtimeSync] Unknown delta operation', op)
        return state
    }
  },

  /**
   * Set nested value in object using path array
   */
  setNestedValue(obj, path, value) {
    if (path.length === 0) return value

    const result = { ...obj }
    let current = result

    for (let i = 0; i < path.length - 1; i++) {
      const key = path[i]
      if (!(key in current) || typeof current[key] !== 'object') {
        current[key] = {}
      } else {
        current[key] = { ...current[key] }
      }
      current = current[key]
    }

    current[path[path.length - 1]] = value
    return result
  },

  /**
   * Delete nested value using path array
   */
  deleteNestedValue(obj, path) {
    if (path.length === 0) return {}

    const result = { ...obj }
    let current = result

    for (let i = 0; i < path.length - 1; i++) {
      const key = path[i]
      if (!(key in current)) return result
      current[key] = { ...current[key] }
      current = current[key]
    }

    delete current[path[path.length - 1]]
    return result
  },

  /**
   * Insert into array at specific index
   */
  arrayInsert(obj, path, value) {
    const arrayPath = path.slice(0, -1)
    const index = parseInt(path[path.length - 1])

    const array = this.getNestedValue(obj, arrayPath) || []
    const newArray = [...array]
    newArray.splice(index, 0, value)

    return this.setNestedValue(obj, arrayPath, newArray)
  },

  /**
   * Delete from array at specific index
   */
  arrayDelete(obj, path) {
    const arrayPath = path.slice(0, -1)
    const index = parseInt(path[path.length - 1])

    const array = this.getNestedValue(obj, arrayPath) || []
    const newArray = [...array]
    newArray.splice(index, 1)

    return this.setNestedValue(obj, arrayPath, newArray)
  },

  /**
   * Get nested value using path array
   */
  getNestedValue(obj, path) {
    let current = obj
    for (const key of path) {
      if (current === null || current === undefined) return undefined
      current = current[key]
    }
    return current
  },

  /**
   * Apply optimistic update to local state
   */
  applyOptimisticUpdate(path, value) {
    const pathArray = path.split('.')
    this.state = this.setNestedValue(this.state, pathArray, value)
    this.updateLocalState(this.state)
  },

  /**
   * Clear confirmed optimistic updates
   */
  clearConfirmedUpdates(delta) {
    // This would compare delta operations with pending updates
    // and clear any that match
  },

  /**
   * Clear all optimistic updates
   */
  clearOptimisticUpdates() {
    // Remove optimistic update indicators from DOM
    this.el.querySelectorAll('.optimistic-update').forEach(el => {
      el.classList.remove('optimistic-update')
    })
  },

  /**
   * Revert optimistic updates on error
   */
  revertOptimisticUpdates() {
    // Request fresh state from server
    this.requestFullState()
  },

  /**
   * Update local DOM state
   */
  updateLocalState(state) {
    // Update data attributes for CSS styling
    this.el.dataset.state = JSON.stringify(state)

    // Trigger custom event for other JavaScript to listen
    this.el.dispatchEvent(new CustomEvent('realtime:state-changed', {
      detail: { state, version: this.version },
      bubbles: true
    }))

    // Update any elements with data-sync-display attributes
    this.el.querySelectorAll('[data-sync-display]').forEach(el => {
      const path = el.dataset.syncDisplay.split('.')
      const value = this.getNestedValue(state, path)

      if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA') {
        el.value = value || ''
      } else {
        el.textContent = value || ''
      }
    })
  },

  /**
   * Show conflict resolution UI using safe DOM methods
   */
  showConflictResolutionUI(conflicts, strategies) {
    // Create or update conflict resolution modal/panel
    let conflictPanel = this.el.querySelector('.conflict-resolution-panel')

    if (!conflictPanel) {
      conflictPanel = document.createElement('div')
      conflictPanel.className = 'conflict-resolution-panel'
      this.el.appendChild(conflictPanel)
    }

    // Clear existing content safely
    conflictPanel.replaceChildren()

    // Create header
    const header = document.createElement('div')
    header.className = 'conflict-header'

    const title = document.createElement('h4')
    title.textContent = 'State Conflicts Detected'
    header.appendChild(title)

    const description = document.createElement('p')
    description.textContent = 'Multiple users modified the same data. Choose how to resolve:'
    header.appendChild(description)

    conflictPanel.appendChild(header)

    // Create conflicts list
    const conflictsList = document.createElement('div')
    conflictsList.className = 'conflicts-list'

    conflicts.forEach(conflict => {
      const conflictItem = this.createConflictItem(conflict)
      conflictsList.appendChild(conflictItem)
    })

    conflictPanel.appendChild(conflictsList)
    conflictPanel.style.display = 'block'
  },

  /**
   * Create conflict item element safely
   */
  createConflictItem(conflict) {
    const conflictItem = document.createElement('div')
    conflictItem.className = 'conflict-item'

    // Field name
    const fieldDiv = document.createElement('div')
    fieldDiv.className = 'conflict-field'
    const fieldLabel = document.createElement('strong')
    fieldLabel.textContent = 'Field: '
    fieldDiv.appendChild(fieldLabel)
    fieldDiv.appendChild(document.createTextNode(conflict.field))
    conflictItem.appendChild(fieldDiv)

    // Values container
    const valuesDiv = document.createElement('div')
    valuesDiv.className = 'conflict-values'

    // Current value
    const currentValueDiv = document.createElement('div')
    currentValueDiv.className = 'value current'
    const currentLabel = document.createElement('label')
    currentLabel.textContent = 'Current Value:'
    currentValueDiv.appendChild(currentLabel)
    const currentCode = document.createElement('code')
    currentCode.textContent = JSON.stringify(conflict.current_value)
    currentValueDiv.appendChild(currentCode)
    valuesDiv.appendChild(currentValueDiv)

    // Incoming value
    const incomingValueDiv = document.createElement('div')
    incomingValueDiv.className = 'value incoming'
    const incomingLabel = document.createElement('label')
    incomingLabel.textContent = 'Incoming Value:'
    incomingValueDiv.appendChild(incomingLabel)
    const incomingCode = document.createElement('code')
    incomingCode.textContent = JSON.stringify(conflict.incoming_value)
    incomingValueDiv.appendChild(incomingCode)
    valuesDiv.appendChild(incomingValueDiv)

    conflictItem.appendChild(valuesDiv)

    // Resolution actions
    const actionsDiv = document.createElement('div')
    actionsDiv.className = 'resolution-actions'

    // Keep current button
    const keepCurrentBtn = document.createElement('button')
    keepCurrentBtn.textContent = 'Keep Current'
    keepCurrentBtn.className = 'btn btn-secondary'
    keepCurrentBtn.addEventListener('click', () => {
      this.resolveConflict('keep_current', conflict.field, JSON.stringify(conflict.current_value))
    })
    actionsDiv.appendChild(keepCurrentBtn)

    // Use incoming button
    const useIncomingBtn = document.createElement('button')
    useIncomingBtn.textContent = 'Use Incoming'
    useIncomingBtn.className = 'btn btn-secondary'
    useIncomingBtn.addEventListener('click', () => {
      this.resolveConflict('use_incoming', conflict.field, JSON.stringify(conflict.incoming_value))
    })
    actionsDiv.appendChild(useIncomingBtn)

    // Manual merge button
    const manualMergeBtn = document.createElement('button')
    manualMergeBtn.textContent = 'Manual Merge'
    manualMergeBtn.className = 'btn btn-primary'
    manualMergeBtn.addEventListener('click', () => {
      this.resolveConflict('manual_merge', conflict.field, null)
    })
    actionsDiv.appendChild(manualMergeBtn)

    conflictItem.appendChild(actionsDiv)
    return conflictItem
  },

  /**
   * Hide conflict resolution UI
   */
  hideConflictResolutionUI() {
    const conflictPanel = this.el.querySelector('.conflict-resolution-panel')
    if (conflictPanel) {
      conflictPanel.style.display = 'none'
    }
  },

  /**
   * Resolve conflict with chosen strategy
   */
  resolveConflict(strategy, field, value) {
    console.debug('[RealtimeSync] Resolving conflict', { strategy, field, value })

    this.channel.push("resolve_conflict", {
      resolution_strategy: strategy,
      field: field,
      resolved_value: value && JSON.parse(value),
      timestamp: Date.now()
    })
      .receive("ok", (response) => {
        console.debug('[RealtimeSync] Conflict resolved', response)
        this.hideConflictResolutionUI()
      })
      .receive("error", (error) => {
        console.error('[RealtimeSync] Conflict resolution failed', error)
        // Show error message to user
      })
  },

  /**
   * Request full state resync
   */
  requestFullState() {
    console.debug('[RealtimeSync] Requesting full state resync')

    this.channel.push("get_current_state", {})
      .receive("ok", (response) => {
        this.handleFullState(response)
      })
      .receive("error", (error) => {
        console.error('[RealtimeSync] Failed to get full state', error)
      })
  },

  /**
   * Update connection status indicator
   */
  updateConnectionIndicator(status) {
    this.el.dataset.connectionStatus = status

    // Update indicator element if it exists
    const indicator = this.el.querySelector('.connection-status')
    if (indicator) {
      indicator.className = `connection-status ${status}`
      const statusText = indicator.querySelector('.status-text')
      if (statusText) {
        statusText.textContent = this.formatConnectionStatus(status)
      }
    }
  },

  /**
   * Update presence indicator
   */
  updatePresenceIndicator(presenceDiff) {
    // Update user count or presence list
    const joins = Object.keys(presenceDiff.joins || {})
    const leaves = Object.keys(presenceDiff.leaves || {})

    console.debug('[RealtimeSync] Presence update', { joins, leaves })

    // This would update UI to show active users
  },

  /**
   * Format connection status for display
   */
  formatConnectionStatus(status) {
    const statusMap = {
      'connected': 'Connected',
      'connecting': 'Connecting...',
      'disconnected': 'Disconnected',
      'error': 'Connection Error'
    }
    return statusMap[status] || 'Unknown'
  },

  /**
   * Schedule reconnection attempt
   */
  scheduleReconnect() {
    if (this.reconnectAttempts >= this.maxReconnectAttempts) {
      console.error('[RealtimeSync] Max reconnection attempts reached')
      return
    }

    const delay = this.reconnectDelay * Math.pow(2, this.reconnectAttempts)
    this.reconnectAttempts++

    console.debug(`[RealtimeSync] Scheduling reconnect in ${delay}ms (attempt ${this.reconnectAttempts})`)

    setTimeout(() => {
      this.reconnect()
    }, delay)
  },

  /**
   * Attempt to reconnect
   */
  reconnect() {
    if (!navigator.onLine) {
      console.debug('[RealtimeSync] Offline, skipping reconnect')
      return
    }

    console.debug('[RealtimeSync] Attempting to reconnect...')
    this.updateConnectionIndicator('connecting')

    try {
      this.socket.connect()
      this.initializeChannel()
    } catch (error) {
      console.error('[RealtimeSync] Reconnect failed', error)
      this.scheduleReconnect()
    }
  },

  /**
   * Update performance metrics
   */
  updateMetrics(type, data = {}) {
    // This would update performance metrics for monitoring
    const metrics = {
      type,
      timestamp: Date.now(),
      ...data
    }

    // Could send to analytics or display in debug panel
    console.debug('[RealtimeSync] Metrics', metrics)
  },

  /**
   * Get value from input element
   */
  getInputValue(input) {
    switch (input.type) {
      case 'checkbox':
        return input.checked
      case 'number':
        return parseFloat(input.value) || 0
      case 'range':
        return parseFloat(input.value)
      default:
        return input.value
    }
  },

  /**
   * Clean up resources
   */
  cleanup() {
    if (this.debounceTimer) {
      clearTimeout(this.debounceTimer)
    }

    if (this.channel) {
      this.channel.leave()
    }

    if (this.socket) {
      this.socket.disconnect()
    }

    // Clear all pending updates
    this.pendingUpdates.clear()
  }
}

export default RealtimeSyncHook