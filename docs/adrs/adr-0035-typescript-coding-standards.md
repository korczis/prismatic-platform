# ADR-0035: TypeScript Coding Standards and Best Practices

**Status:** Approved  
**Date:** 2024-12-28  
**Supersedes:** N/A  
**Superseded by:** N/A  

## Summary

Establish comprehensive TypeScript coding standards and best practices for the Prismatic multi-agent system. This ADR defines atomic file organization, strict type safety, consistent naming conventions, and maintainable code architecture patterns to ensure high-quality, scalable TypeScript development.

## Context

With the transition to TypeScript in ADR-0034, we need clear, enforceable coding standards that promote:

### Current Challenges
- **Inconsistent Code Organization**: Mixed responsibilities within single files
- **Type Safety Gaps**: Insufficient use of TypeScript's type system capabilities
- **Maintenance Complexity**: Difficulty navigating and understanding code structure
- **Team Scalability**: Need for standards that work across multiple contributors
- **Tool Integration**: Consistent configuration across development tools

### Strategic Requirements
- **Atomic Architecture**: One responsibility per file for maximum modularity
- **Type Safety First**: Leverage TypeScript's full type system capabilities
- **Developer Experience**: Standards that enhance productivity and reduce errors
- **Code Quality**: Maintainable, readable, and testable code patterns
- **Performance**: Efficient bundling and runtime characteristics

## Decision

**Adopt comprehensive TypeScript coding standards** organized around the following principles:

### 1. Atomic File Organization

#### Core Principle: One Responsibility Per File
```typescript
// ✅ Good: types/user.ts
export interface User {
  id: string;
  name: string;
  email: string;
}

// ✅ Good: services/user-service.ts
export class UserService {
  // Single responsibility: user operations
}

// ✅ Good: components/user-card.ts
export class UserCard {
  // Single responsibility: user display component
}

// ❌ Bad: user.ts (multiple responsibilities)
export interface User { /* ... */ }
export class UserService { /* ... */ }
export class UserCard { /* ... */ }
```

#### File Naming Conventions
```
Domain/Feature Organization:
src/
├── types/
│   ├── user.ts              # User interface definitions
│   ├── chat-message.ts      # ChatMessage type definitions
│   └── api-response.ts      # API response types
├── services/
│   ├── user-service.ts      # User business logic
│   ├── chat-service.ts      # Chat functionality
│   └── api-client.ts        # HTTP client service
├── components/
│   ├── user-card.ts         # User display component
│   ├── message-bubble.ts    # Message display component
│   └── chat-input.ts        # Chat input component
├── utils/
│   ├── date-formatter.ts    # Date formatting utilities
│   ├── validation.ts        # Input validation
│   └── constants.ts         # Application constants
└── hooks/
    ├── user-hooks.ts        # User-related LiveView hooks
    ├── chat-hooks.ts        # Chat LiveView hooks
    └── theme-hooks.ts       # Theme management hooks
```

### 2. Naming Conventions

#### File Names
- **kebab-case** for all file names: `user-service.ts`, `chat-message.ts`
- **Descriptive and specific**: `email-validator.ts` not `validator.ts`
- **Consistent suffixes**: `-service.ts`, `-component.ts`, `-hook.ts`, `-util.ts`

#### Type and Interface Names
```typescript
// ✅ Interfaces: PascalCase with descriptive names
export interface UserProfile {
  id: string;
  displayName: string;
}

// ✅ Types: PascalCase, often with suffix
export type UserRole = "admin" | "user" | "guest";
export type ApiResponse<T> = Success<T> | ErrorResponse;

// ✅ Enums: PascalCase
export enum ConnectionStatus {
  Connected = "connected",
  Disconnected = "disconnected",
  Reconnecting = "reconnecting",
}

// ✅ Classes: PascalCase
export class UserService {
  // Implementation
}
```

#### Function and Variable Names
```typescript
// ✅ Functions: camelCase, descriptive verbs
export function formatUserDisplayName(user: User): string { /* ... */ }
export function validateEmailAddress(email: string): boolean { /* ... */ }

// ✅ Variables: camelCase, descriptive nouns
const currentUser: User = getCurrentUser();
const isUserLoggedIn: boolean = checkAuthStatus();

// ✅ Constants: SCREAMING_SNAKE_CASE
export const MAX_MESSAGE_LENGTH = 2000;
export const API_ENDPOINTS = {
  USERS: "/api/users",
  MESSAGES: "/api/messages",
} as const;
```

### 3. Type Safety Standards

#### Strict Type Configuration
```json
// tsconfig.json requirements
{
  "compilerOptions": {
    "strict": true,
    "noImplicitAny": true,
    "strictNullChecks": true,
    "strictFunctionTypes": true,
    "noImplicitReturns": true,
    "noImplicitThis": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "exactOptionalPropertyTypes": true
  }
}
```

#### Type Definition Patterns
```typescript
// ✅ Explicit return types for public functions
export function processUserData(user: User): Promise<ProcessedUser> {
  return processAsync(user);
}

// ✅ Generic constraints
export interface Repository<T extends { id: string }> {
  findById(id: string): Promise<T | null>;
  save(entity: T): Promise<T>;
}

// ✅ Discriminated unions for type safety
export type ApiResult<T> = 
  | { success: true; data: T }
  | { success: false; error: string };

// ✅ Branded types for domain safety
export type UserId = string & { readonly __brand: unique symbol };
export type EmailAddress = string & { readonly __brand: unique symbol };
```

#### Error Handling Patterns
```typescript
// ✅ Result pattern for error handling
export type Result<T, E = Error> = 
  | { ok: true; value: T }
  | { ok: false; error: E };

export async function fetchUser(id: UserId): Promise<Result<User, ApiError>> {
  try {
    const user = await apiClient.getUser(id);
    return { ok: true, value: user };
  } catch (error) {
    return { ok: false, error: new ApiError(error.message) };
  }
}
```

### 4. Import/Export Standards

#### Export Patterns
```typescript
// ✅ Named exports preferred over default exports
export class UserService { /* ... */ }
export interface User { /* ... */ }
export type UserRole = "admin" | "user";

// ✅ Default export only for single-purpose modules
// services/api-client.ts
export default class ApiClient { /* ... */ }

// ✅ Re-exports for clean module interfaces
// types/index.ts
export type { User } from "./user";
export type { ChatMessage } from "./chat-message";
export type { ApiResponse } from "./api-response";
```

#### Import Organization
```typescript
// ✅ Import order and grouping
// 1. Node modules
import { Observable } from "rxjs";
import { Socket } from "phoenix";

// 2. Internal modules (absolute paths)
import type { User } from "@/types/user";
import { UserService } from "@/services/user-service";
import { formatDate } from "@/utils/date-formatter";

// 3. Relative imports (same directory only)
import { validateInput } from "./validation";
```

### 5. Documentation Standards

#### TSDoc Comments
```typescript
/**
 * Manages user authentication and profile operations.
 * 
 * @example
 * ```typescript
 * const userService = new UserService(apiClient);
 * const user = await userService.getCurrentUser();
 * ```
 */
export class UserService {
  /**
   * Retrieves the currently authenticated user.
   * 
   * @returns Promise that resolves to the current user or null if not authenticated
   * @throws {AuthenticationError} When the user session is invalid
   */
  public async getCurrentUser(): Promise<User | null> {
    // Implementation
  }

  /**
   * Updates user profile information.
   * 
   * @param userId - The unique identifier of the user to update
   * @param updates - Partial user data containing fields to update
   * @returns Promise that resolves to the updated user
   * 
   * @example
   * ```typescript
   * const updatedUser = await userService.updateProfile(userId, {
   *   displayName: "New Name"
   * });
   * ```
   */
  public async updateProfile(
    userId: UserId,
    updates: Partial<Pick<User, "displayName" | "email">>
  ): Promise<User> {
    // Implementation
  }
}
```

#### Interface Documentation
```typescript
/**
 * Represents a user in the Prismatic system.
 */
export interface User {
  /** Unique identifier for the user */
  readonly id: UserId;
  
  /** User's display name shown in the interface */
  displayName: string;
  
  /** User's email address for authentication and notifications */
  email: EmailAddress;
  
  /** 
   * User's role determining permissions and access levels
   * @default "user"
   */
  role: UserRole;
  
  /** 
   * Timestamp when the user account was created
   * @format ISO 8601 date string
   */
  readonly createdAt: string;
  
  /**
   * Optional user preferences for UI customization
   */
  preferences?: UserPreferences;
}
```

### 6. Class and Function Design

#### Class Structure
```typescript
/**
 * Service class for managing chat operations.
 */
export class ChatService {
  // ✅ Private fields first
  private readonly apiClient: ApiClient;
  private readonly eventEmitter: EventEmitter;
  
  // ✅ Public properties
  public readonly maxMessageLength: number = 2000;
  
  /**
   * Creates a new ChatService instance.
   */
  constructor(
    apiClient: ApiClient,
    eventEmitter: EventEmitter
  ) {
    this.apiClient = apiClient;
    this.eventEmitter = eventEmitter;
  }
  
  // ✅ Public methods
  public async sendMessage(content: string, channelId: string): Promise<Result<ChatMessage, SendError>> {
    // Implementation
  }
  
  // ✅ Private methods last
  private validateMessageContent(content: string): boolean {
    return content.length <= this.maxMessageLength && content.trim().length > 0;
  }
}
```

#### Function Design Principles
```typescript
// ✅ Pure functions when possible
export function calculateMessageTimestamp(date: Date): string {
  return date.toISOString();
}

// ✅ Single responsibility
export function validateEmailFormat(email: string): boolean {
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  return emailRegex.test(email);
}

// ✅ Immutable data patterns
export function updateUserPreferences(
  user: User, 
  updates: Partial<UserPreferences>
): User {
  return {
    ...user,
    preferences: {
      ...user.preferences,
      ...updates,
    },
  };
}
```

### 7. Testing Standards

#### Test File Organization
```
src/
├── services/
│   ├── user-service.ts
│   └── user-service.test.ts      # Co-located with source
├── utils/
│   ├── validation.ts
│   └── validation.test.ts
└── types/
    └── __tests__/               # Type tests in dedicated folder
        ├── user.test-d.ts       # Type-level tests
        └── api-response.test-d.ts
```

#### Test Patterns
```typescript
// user-service.test.ts
import { describe, test, expect, beforeEach } from "vitest";
import { UserService } from "./user-service";
import type { User } from "@/types/user";

describe("UserService", () => {
  let userService: UserService;
  let mockApiClient: MockApiClient;

  beforeEach(() => {
    mockApiClient = createMockApiClient();
    userService = new UserService(mockApiClient);
  });

  describe("getCurrentUser", () => {
    test("should return user when authenticated", async () => {
      // Arrange
      const expectedUser: User = createTestUser();
      mockApiClient.getUser.mockResolvedValue(expectedUser);

      // Act
      const result = await userService.getCurrentUser();

      // Assert
      expect(result).toEqual(expectedUser);
    });

    test("should return null when not authenticated", async () => {
      // Arrange
      mockApiClient.getUser.mockResolvedValue(null);

      // Act
      const result = await userService.getCurrentUser();

      // Assert
      expect(result).toBeNull();
    });
  });
});
```

### 8. Performance and Bundle Optimization

#### Import Strategies
```typescript
// ✅ Tree-shakeable imports
import { debounce } from "lodash-es";

// ❌ Avoid default imports from large libraries
import _ from "lodash"; // Imports entire library

// ✅ Dynamic imports for code splitting
export async function loadChatModule(): Promise<typeof import("./chat-module")> {
  return import("./chat-module");
}
```

#### Type-Only Imports
```typescript
// ✅ Use type-only imports when possible
import type { User } from "@/types/user";
import type { ApiClient } from "@/services/api-client";

// ✅ Mixed imports with explicit type imports
import { UserService, type UserServiceConfig } from "@/services/user-service";
```

## Implementation Guidelines

### 1. File Creation Checklist
- [ ] Single responsibility (one class/interface/type per file)
- [ ] Descriptive kebab-case filename
- [ ] Proper TSDoc documentation
- [ ] Explicit return types for public functions
- [ ] Proper import organization
- [ ] Co-located test file
- [ ] Export consistency

### 2. Code Review Standards
- [ ] All public APIs documented with TSDoc
- [ ] No `any` types without explicit justification
- [ ] Functions have explicit return types
- [ ] Error handling follows Result pattern
- [ ] Proper type narrowing and guards
- [ ] No unused imports or variables

### 3. Tooling Configuration

#### ESLint Rules Enforcement
```json
{
  "rules": {
    "@typescript-eslint/explicit-function-return-type": "error",
    "@typescript-eslint/no-explicit-any": "error",
    "@typescript-eslint/no-unused-vars": "error",
    "@typescript-eslint/prefer-readonly": "error",
    "@typescript-eslint/explicit-member-accessibility": "error",
    "import/order": ["error", {
      "groups": ["builtin", "external", "internal", "parent", "sibling"],
      "newlines-between": "always"
    }]
  }
}
```

#### Prettier Configuration
```json
{
  "printWidth": 100,
  "tabWidth": 2,
  "useTabs": false,
  "semi": true,
  "singleQuote": false,
  "quoteProps": "as-needed",
  "trailingComma": "all",
  "bracketSpacing": true,
  "arrowParens": "always"
}
```

## Migration Strategy

### Phase 1: Core Standards (Week 1)
- Implement file naming conventions
- Set up ESLint/Prettier configuration
- Create type definition structure
- Document coding standards

### Phase 2: Code Organization (Week 2)
- Split existing multi-responsibility files
- Implement atomic file structure
- Add comprehensive TSDoc documentation
- Set up testing patterns

### Phase 3: Type Safety (Week 3)
- Eliminate all `any` types
- Implement Result pattern for error handling
- Add branded types for domain safety
- Strengthen type constraints

### Phase 4: Quality Assurance (Week 4)
- Add automated checks in CI/CD
- Create code review checklists
- Implement pre-commit hooks
- Training and documentation

## Benefits

### Developer Experience
✅ **Predictable Code Organization**: Developers can quickly locate and understand code  
✅ **Enhanced IDE Support**: Better autocompletion, refactoring, and error detection  
✅ **Reduced Cognitive Load**: Single responsibility files are easier to understand  
✅ **Faster Onboarding**: Clear standards reduce learning curve for new contributors  

### Code Quality
✅ **Type Safety**: Comprehensive use of TypeScript's type system prevents runtime errors  
✅ **Maintainability**: Atomic organization makes changes safer and more isolated  
✅ **Testability**: Single responsibility makes unit testing straightforward  
✅ **Documentation**: TSDoc ensures all public APIs are properly documented  

### Performance
✅ **Tree Shaking**: Atomic exports enable better dead code elimination  
✅ **Code Splitting**: Single-purpose modules support efficient lazy loading  
✅ **Bundle Analysis**: Clear module boundaries make bundle optimization easier  

## Consequences

### Trade-offs
⚠️ **Initial Overhead**: Refactoring existing code requires significant upfront effort  
⚠️ **File Proliferation**: More files means more navigation (mitigated by clear naming)  
⚠️ **Import Verbosity**: More explicit imports may increase boilerplate  

### Enforcement Mechanisms
- Pre-commit hooks with ESLint/Prettier validation
- CI/CD pipeline type checking and tests
- Code review checklist enforcement
- Automated file organization validation

## Related ADRs
- **ADR-0034**: UI Rebuild TypeScript + Flowbite (foundational decision)
- **ADR-0031**: Frontend Conventions Governance (styling standards)
- **ADR-0009**: Mix Task Architecture - Dot Notation (backend organization patterns)

## Future Considerations
- Advanced TypeScript features (conditional types, template literals)
- Dependency injection patterns for better testability
- Code generation tools for reducing boilerplate
- Integration with Phoenix LiveView type definitions
- Monorepo considerations for shared types

---

**Decision Authority:** Architecture Team  
**Enforcement:** Immediate (via tooling configuration)  
**Review Schedule:** Quarterly refinement based on developer feedback  
**Training Required:** TypeScript best practices workshop for all contributors

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
