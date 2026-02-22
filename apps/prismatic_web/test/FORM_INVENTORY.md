# Form Inventory - Prismatic Platform

**Date**: 2025-10-04
**Purpose**: Complete catalog of all forms and inputs for comprehensive testing

## Forms Identified

### 1. OSINT Analysis Forms (`OsintAnalyzeLive`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex`

#### Email OSINT Form
- **Submit Event**: `start_analysis`
- **Payload**: `%{"email_osint" => params}`
- **Inputs**:
  - `target_email` (text, required) - Email address to analyze
  - `operation_profile` (select, optional) - comprehensive/quick/deep
  - `modules` (checkbox array, optional) - Analysis modules to enable
  - `meilisearch_indexing` (checkbox, optional) - Enable search indexing
  - `archer_coordination` (checkbox, optional) - Coordinate ARCHER agents

#### Generic Analysis Form
- **Submit Event**: `start_analysis`
- **Payload**: `%{"analysis" => params}`
- **Inputs**:
  - `type` (text, required) - Analysis type (domain/ip/phone/social)
  - `target` (text, required) - Target identifier
  - `content` (textarea, optional) - Content for text analysis
  - `operation_profile` (select, optional) - comprehensive/quick/deep
  - `modules` (checkbox array, optional) - Analysis modules

#### Bulk Analysis Form
- **Submit Event**: `start_analysis`
- **Payload**: `%{"bulk_analysis" => params}`
- **Inputs**:
  - `targets` (textarea, required) - Multiple targets (one per line)
  - `batch_size` (number, optional, default: 10) - Batch size
  - `delay_between_batches` (number, optional, default: 5) - Delay in seconds

### 2. Due Diligence Investigation Form (`DueDiligenceLive`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex`

#### Start Investigation Form
- **Submit Event**: `start_investigation`
- **Payload**: `%{"subject" => subject}`
- **Inputs**:
  - `subject` (text, required) - Investigation subject (person/company)

### 3. OSINT Reports Forms (`OsintReportsLiveEnhanced`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/osint_reports_live_enhanced.ex`

#### Search Form
- **Submit Event**: `search`
- **Payload**: `%{"search" => search_params}`
- **Inputs**:
  - `query` (text, optional) - Search query string

#### Filter Form
- **Submit Event**: `filter`
- **Payload**: `%{"filter" => filter_params}`
- **Inputs**:
  - Multiple filter fields (varies by report type)

#### Create Report Form
- **Submit Event**: `create_report`
- **Payload**: `%{"report" => report_attrs}`
- **Inputs**:
  - `title` (text, required) - Report title
  - `report_type` (select, required) - Type of OSINT report
  - `target` (text, required) - Investigation target
  - `description` (textarea, optional) - Report description
  - `metadata` (JSON, optional) - Additional metadata

#### Edit Report Form
- **Submit Event**: `update_report`
- **Payload**: `%{"report" => report_attrs}`
- **Inputs**: Same as Create Report Form

### 4. Settings Forms

#### System Settings Form (`SettingsSystemLive`)
**Location**: `apps/prismatic_web/lib/prismatic_web/live/settings_system_live.ex`

- **Submit Event**: `save_settings`
- **Inputs**:
  - System configuration fields (TBD)

#### Security Settings Form (`SettingsSecurityLive`)
**Location**: `apps/prismatic_web/lib/prismatic_web/live/settings_security_live.ex`

- **Submit Event**: `save_security`
- **Inputs**:
  - Security configuration fields (TBD)

### 5. Blackboard Forms (`BlackboardLive`, `BlackboardFramesLive`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/blackboard*.ex`

Forms to be documented after inspection.

### 6. LLM Hub Forms (`LlmHubLive`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex`

Forms to be documented after inspection.

### 7. Migration Forms (`MigrationLive`)

**Location**: `apps/prismatic_web/lib/prismatic_web/live/migration_live.ex`

Forms to be documented after inspection.

## Input Types Inventory

### Text Inputs
- Email addresses (with validation)
- URLs/domains
- IP addresses
- Phone numbers
- Names (person/company)
- Search queries

### Textarea Inputs
- Bulk targets (newline-separated)
- Content analysis
- Descriptions

### Select Inputs
- Operation profiles (comprehensive/quick/deep)
- Report types
- Analysis modules

### Checkbox Inputs
- Module selection (multi-select)
- Feature toggles (meilisearch_indexing, archer_coordination)
- Bulk selection

### Number Inputs
- Batch sizes
- Delays/timeouts
- Pagination controls

### Date/DateTime Inputs
- Date ranges for filtering
- Scheduled analysis times

## Validation Requirements

### Required Fields
- `target_email` - Must be valid email format
- `subject` - Must be non-empty
- `target` - Must match type-specific format (email/domain/IP)
- `title` - Must be non-empty for reports

### Optional Fields
- `operation_profile` - Defaults to "comprehensive"
- `batch_size` - Defaults to 10
- `delay_between_batches` - Defaults to 5

### Format Validations
- Email: RFC 5322 compliant
- Domain: Valid domain name format
- IP: IPv4 or IPv6 format
- Phone: International format support

### Length Constraints
- `title`: 1-200 characters
- `description`: 0-5000 characters
- `search_query`: 0-500 characters

## Form Events Inventory

### Submit Events
- `start_analysis` - Start OSINT analysis
- `start_investigation` - Start DD investigation
- `create_report` - Create new report
- `update_report` - Update existing report
- `save_settings` - Save system settings
- `save_security` - Save security settings

### Change Events
- `search` - Live search filtering
- `filter` - Apply filters
- `clear_filters` - Reset filters

### Selection Events
- `select_report` - Select single report
- `select_all` - Select all reports
- `bulk_action` - Perform bulk action

## Testing Strategy

### Unit Tests
1. Test each form submission handler
2. Test validation rules
3. Test error handling
4. Test success flows

### Property-Based Tests
1. Email validation with random valid/invalid emails
2. Domain validation with random domains
3. IP address validation (IPv4/IPv6)
4. Phone number validation
5. Bulk input parsing (varying line counts)
6. XSS/injection prevention
7. Unicode handling

### Integration Tests
1. Complete form workflows
2. Real-time updates after submission
3. Error message display
4. Flash message display
5. Navigation after successful submission

## Next Steps
1. ✅ Complete form catalog
2. 🔄 Inspect remaining LiveView files for forms
3. ⏳ Create comprehensive unit tests
4. ⏳ Create property-based tests with StreamData
5. ⏳ Create integration tests
6. ⏳ Run test suite and verify coverage

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
