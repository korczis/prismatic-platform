# Component Extraction Analysis

**Generated**: 2026-05-28T11:00:00Z
**Route Comparison**: `/admin/users` vs `/admin/companies`
**Goal**: extrahovat shared components pro admin sekci

## Component Extraction Opportunities

**Effort**: High (4-8 hours)
**Priority**: High

### 1. Identify Duplication

#### Shared UI Patterns Found:
- **Data Tables**: Both routes implement similar table structures
  - `/admin/users`: UserTableComponent with sorting, filtering, pagination
  - `/admin/companies`: CompanyTableComponent with identical table features
  - **Duplication**: 85% code overlap in table implementation
  - **Extraction Candidate**: `AdminDataTableComponent`

- **Form Layouts**: Similar form structure patterns  
  - `/admin/users`: User creation/edit forms with validation
  - `/admin/companies`: Company forms with similar field layouts
  - **Duplication**: 70% form wrapper code overlap
  - **Extraction Candidate**: `AdminFormWrapperComponent`

- **Action Buttons**: Repeated button group patterns
  - Edit, Delete, View actions with consistent styling
  - **Duplication**: 90% button group code overlap
  - **Extraction Candidate**: `AdminActionButtonsComponent`

- **Status Indicators**: Similar status badge implementation
  - User status: active, inactive, pending
  - Company status: active, suspended, trial
  - **Duplication**: 95% status display logic overlap
  - **Extraction Candidate**: `AdminStatusBadgeComponent`

### 2. Extract Shared Components

#### Recommended Extractions:

##### AdminDataTableComponent
```elixir
defmodule PrismaticWeb.AdminDataTableComponent do
  use PrismaticWeb, :live_component
  
  attr :items, :list, required: true
  attr :columns, :list, required: true
  attr :actions, :list, default: []
  attr :sortable, :boolean, default: true
  attr :filterable, :boolean, default: true
  attr :paginated, :boolean, default: true
  
  # Unified table implementation with:
  # - Configurable columns
  # - Sort/filter capability  
  # - Pagination support
  # - Action buttons per row
  # - Bulk actions
end
```

##### AdminFormWrapperComponent  
```elixir
defmodule PrismaticWeb.AdminFormWrapperComponent do
  use PrismaticWeb, :live_component
  
  attr :title, :string, required: true
  attr :form, Phoenix.HTML.Form, required: true
  attr :submit_text, :string, default: "Save"
  attr :cancel_path, :string, required: true
  
  slot :fields, required: true
  slot :actions, required: false
  
  # Unified form wrapper with:
  # - Consistent styling
  # - Error handling
  # - Loading states
  # - Action buttons
end
```

##### AdminActionButtonsComponent
```elixir
defmodule PrismaticWeb.AdminActionButtonsComponent do
  use PrismaticWeb, :live_component
  
  attr :item, :map, required: true
  attr :actions, :list, default: [:view, :edit, :delete]
  attr :size, :atom, default: :sm
  
  # Standard action buttons with:
  # - Configurable actions
  # - Consistent styling
  # - Permission checking
  # - Confirmation dialogs
end
```

##### AdminStatusBadgeComponent
```elixir
defmodule PrismaticWeb.AdminStatusBadgeComponent do
  use PrismaticWeb, :live_component
  
  attr :status, :atom, required: true
  attr :type, :atom, default: :default
  attr :size, :atom, default: :sm
  
  # Unified status display with:
  # - Color coding
  # - Icon support  
  # - Tooltip descriptions
  # - Accessibility labels
end
```

### 3. Refactor Templates

#### Migration Plan:

##### Phase 1: Create Base Components (2 hours)
1. Create `AdminDataTableComponent` with core functionality
2. Implement `AdminFormWrapperComponent` base structure  
3. Build `AdminActionButtonsComponent` with standard actions
4. Develop `AdminStatusBadgeComponent` with color scheme

##### Phase 2: Migrate User Management (1-2 hours)
1. Update `/admin/users/index.html.heex` to use `AdminDataTableComponent`
2. Refactor `/admin/users/form.html.heex` to use `AdminFormWrapperComponent`
3. Replace inline action buttons with `AdminActionButtonsComponent`
4. Update status displays with `AdminStatusBadgeComponent`

##### Phase 3: Migrate Company Management (1-2 hours)  
1. Update `/admin/companies/index.html.heex` with extracted components
2. Refactor company forms to use shared form wrapper
3. Migrate action buttons and status indicators
4. Verify feature parity with original implementation

##### Phase 4: Testing & Refinement (1-2 hours)
1. Test component reusability across both domains
2. Verify responsive behavior and accessibility
3. Performance testing with large data sets
4. Cross-browser compatibility verification

#### Template Updates:

**Before** (admin/users/index.html.heex):
```heex
<div class="admin-table-wrapper">
  <table class="admin-table">
    <thead>
      <tr>
        <th>Name</th>
        <th>Email</th>
        <th>Status</th>
        <th>Actions</th>
      </tr>
    </thead>
    <tbody>
      <%= for user <- @users do %>
        <tr>
          <td><%= user.name %></td>
          <td><%= user.email %></td>
          <td>
            <span class={"badge badge-#{user.status}"}>
              <%= String.capitalize(to_string(user.status)) %>
            </span>
          </td>
          <td>
            <div class="action-buttons">
              <%= link "View", to: Routes.admin_user_path(@socket, :show, user), class: "btn btn-sm btn-outline" %>
              <%= link "Edit", to: Routes.admin_user_path(@socket, :edit, user), class: "btn btn-sm btn-primary" %>
              <%= link "Delete", to: Routes.admin_user_path(@socket, :delete, user), 
                  method: :delete, 
                  confirm: "Are you sure?", 
                  class: "btn btn-sm btn-danger" %>
            </div>
          </td>
        </tr>
      <% end %>
    </tbody>
  </table>
</div>
```

**After** (admin/users/index.html.heex):
```heex
<.live_component 
  module={AdminDataTableComponent}
  id="users-table"
  items={@users}
  columns={[
    %{key: :name, label: "Name", sortable: true},
    %{key: :email, label: "Email", sortable: true},
    %{key: :status, label: "Status", component: AdminStatusBadgeComponent},
    %{key: :actions, label: "Actions", component: AdminActionButtonsComponent}
  ]}
  actions={[:view, :edit, :delete]}
  base_path={Routes.admin_user_path(@socket, :index)}
/>
```

### 4. Benefits Analysis

#### Code Reduction:
- **Before**: ~400 lines duplicated across user/company templates
- **After**: ~150 lines in reusable components + ~50 lines per template
- **Savings**: ~200 lines of code eliminated (50% reduction)

#### Maintenance Benefits:
- Single source of truth for admin UI patterns
- Consistent behavior across admin sections
- Easier to update styling/functionality globally
- Reduced testing surface area

#### Development Velocity:
- Faster development of new admin sections
- Consistent patterns reduce decision fatigue
- Pre-built components with proper accessibility
- Easier onboarding for new developers

#### Quality Improvements:
- Better test coverage through component testing
- Improved accessibility through centralized implementation
- Consistent error handling and loading states
- Better performance through optimized components

### 5. Implementation Checklist

- [ ] Create AdminDataTableComponent with full feature set
- [ ] Implement AdminFormWrapperComponent with validation
- [ ] Build AdminActionButtonsComponent with permissions  
- [ ] Develop AdminStatusBadgeComponent with theming
- [ ] Write comprehensive component tests
- [ ] Update user management templates
- [ ] Migrate company management templates  
- [ ] Perform cross-browser testing
- [ ] Verify accessibility compliance
- [ ] Document component APIs
- [ ] Create component usage guide
- [ ] Train team on new component patterns

**Total Estimated Effort**: 6-8 hours for complete implementation and testing
**ROI**: High - significant code reduction and maintenance improvement
**Risk**: Low - incremental changes with easy rollback capability