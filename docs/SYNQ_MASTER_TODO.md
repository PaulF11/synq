# SYNQ Master Development To-Do

This checklist tracks remaining product work. It records current implementation status without changing the application.

## Demo Mode Removal and Real Student Authentication

**Current status:** Demo mode has been removed from the Flutter application. The backend never implemented a separate demo-authentication mode. Remaining work is interface-level production verification and any externally blocked capabilities.

### Audit summary

Demo behavior currently exists in these areas:

- `lib/screens/auth_screen.dart`
  - `_AuthScreenState.build()` renders `Continue in demo mode` when `!kReleaseMode`.
  - The button calls `SynqState.signIn()`.
- `lib/state/synq_state.dart`
  - `SynqState` initializes `demoMode = false`, `authenticated = false`, and a hardcoded Sofia Reyes identity.
  - `signIn()` creates a local authenticated demo session with no backend token or student ID.
  - `restoreSession()`, `login()`, `register()`, `signOut()`, and `_applyProfile()` contain the live authentication path that must remain after demo removal.
  - `refreshLiveData()` clears existing collections and loads quizzes, discussions, and materials from the backend; it returns immediately in demo mode.
  - `saveProfile()` and `loadDemoProfile()` persist demo profile fields and avatar data in `SharedPreferences` under `synq_demo_*` keys.
  - `addDiscussion()` and `addMaterial()` add local objects to in-memory collections.
  - Initial `quizzes`, `discussions`, and `materials` collections contain demo or starter data before live refresh.
- `lib/models/demo_models.dart`
  - Defines the in-memory `QuizSummary`, `DiscussionPost`, and `StudyMaterial` models used by both demo and live state.
- `lib/models/quiz_content.dart`
  - Defines `DemoQuizContent` and `demoQuizContent`. This is legitimate predetermined starter quiz content and must be preserved; its class/name may be renamed later, but its quiz content must not be deleted.
- `lib/screens/dashboard_screen.dart`
  - `DashboardScreen.build()` selects `_LiveDashboard` for live users and a hardcoded demo dashboard for demo users.
  - `_MetricGrid` contains fixed values such as `86%`, `24`, `12.5 h`, and `#42`.
  - `_LearningChart`, `_WeeklyGoal`, `_AvailableQuizzes`, `_CommunityCard`, `_RecentActivity`, and `_LeaderboardPreview` contain placeholder/demo presentation data.
- `lib/screens/module_screens.dart`
  - `QuizzesScreen` suppresses live loading status in demo mode and uses demo quiz content.
  - `_QuizzesScreenState._startQuiz()` uses `demoQuizContent` and local scoring when `demoMode` is true.
  - `DiscussionsScreen._showPostDialog()` creates local discussion posts and uses the `Post locally` workflow.
  - `_openDiscussion()` explicitly rejects demo discussions as not connected to the backend.
  - `FriendsScreen.initState()` returns empty demo friend data and does not call the backend.
  - `ProgressScreen` and `LeaderboardScreen` show demo-only placeholder messages and return empty local futures.
  - `ProfileScreen._load()`, `_save()`, `_demoNotice()`, and `saveProfile()` use device-only profile persistence.
  - `_accountSettings()` disables password changes in demo mode.
  - `NotificationsScreen.initState()` and `build()` return empty demo notifications and placeholder text.
- `lib/widgets/synq_shell.dart`
  - `_TopHeader` displays `DEMO DATA` / `DEMO` labels based on `SynqState.demoMode`.
- `lib/screens/synq_app.dart`
  - `_SynqHome` routes authenticated demo users to the same application modules without requiring a backend session.
- `lib/services/synq_api.dart`
  - Provides the real registration, login, session, profile, and module APIs. It contains no demo authentication implementation, but its `SYNQ_API_URL`/`API_BASE_URL` configuration must be verified for Render use.
- `test/widget_test.dart`
  - Contains demo-mode navigation, quiz, discussion, profile, avatar, logout, and demo-login tests. These tests must be replaced or adapted to real authenticated fixtures after removal.

The backend currently has no demo-login route or demo data fallback. Backend test fixtures and legitimate starter quiz records are not demo-mode application data and must be preserved.

### Removal checklist

| Item | Current status | Relevant paths and symbols | Dependencies | Verification required before completion |
|---|---|---|---|---|
| Remove demo login and demo credentials | **DONE:** The development-only login button, `SynqState.signIn()`, and Sofia Reyes/demo email are removed. | `lib/screens/auth_screen.dart` (`_AuthScreenState.build`); `lib/state/synq_state.dart` (`signIn`, initial `userEmail`) | Real Render URL, working registration/login, secure session handling | Confirm no demo-login button or demo email exists; register and log in through the Flutter UI; confirm only real backend sessions are accepted. |
| Remove demo-only authentication workflows | **DONE:** Authentication now requires `SynqApi` login or registration and a backend-issued session. | `lib/state/synq_state.dart` (`signIn`, `demoMode`); `lib/screens/synq_app.dart` (`_SynqHome`) | Verified backend auth contracts and session persistence | Confirm unauthenticated users remain on auth; login/register require a valid backend response; invalid sessions are cleared or rejected. |
| Remove hardcoded demo student accounts and profiles | **DONE:** Hardcoded Sofia Reyes identity and demo profile fields are removed; live profile values come from `/api/profile/me`. | `lib/state/synq_state.dart` (`userName`, `userEmail`, profile fields); `lib/screens/module_screens.dart` (`ProfileScreen`); `test/widget_test.dart` | Real profile API response and account seeding decisions | Confirm all displayed identity fields come from `/api/profile/me`; no Sofia/demo student text remains in production UI. |
| Remove mock sessions and authentication fallbacks | **DONE:** No local authenticated session fallback remains; saved-token restoration and backend session validation are authoritative. | `lib/state/synq_state.dart` (`signIn`, `restoreSession`, `signOut`, `login`, `register`); `lib/services/synq_api.dart` (`savedToken`, `clearToken`, `me`, `logout`) | Stable token storage, backend session revocation, API error handling | Test session persistence across refresh/restart, logout revocation, expired-token cleanup, and unauthenticated protected-route rejection. |
| Remove fake messages and conversations | **DONE in UI:** No fake conversation objects or demo fallback remain. **UNVERIFIED:** Full Flutter send/history workflow needs real account verification. | `lib/screens/collaboration_screens.dart`; `lib/state/synq_state.dart`; `lib/services/synq_api.dart` (`getConversations`, `createConversation`, `getMessages`, `sendMessage`) | Connected student records and working message endpoints | Open conversations in Flutter, send messages, refresh, and verify persisted sender/timestamp/history from Aiven. |
| Remove simulated connections | **DONE in UI:** Demo friend-data fallback is removed. **UNVERIFIED:** Full Flutter request/accept/remove workflow needs real account verification. | `lib/screens/module_screens.dart` (`FriendsScreen`); `lib/screens/collaboration_screens.dart`; `lib/services/synq_api.dart` (`getConnections`, `getConnectionRequests`, `sendConnectionRequest`, `respondFriendRequest`) | Real accepted connections and request state | Send, accept, decline, cancel, and remove requests through Flutter; confirm database-backed status and authorization. |
| Remove fake notifications and demo discussion content | **DONE:** Seeded discussions and placeholder notifications are removed; notifications and discussions use backend APIs. | `lib/state/synq_state.dart` (`discussions`, `addDiscussion`); `lib/screens/module_screens.dart` (`DiscussionsScreen`, `NotificationsScreen`); `lib/services/synq_api.dart` (`getNotifications`, `createDiscussion`, discussion/reply/vote APIs) | Live discussion and notification endpoints, real action-generated notifications | Create/reply/vote/accept discussions and verify notifications created by real actions; no demo posts or placeholder notices remain. |
| Remove mock quiz results and dashboard statistics | **DONE:** Hardcoded dashboard metrics, activity, and local quiz scoring fallback are removed; live quiz/progress APIs are used. | `lib/screens/dashboard_screen.dart` (`_MetricGrid`, `_LearningChart`, `_WeeklyGoal`, `_AvailableQuizzes`, `_RecentActivity`, `_LeaderboardPreview`); `lib/screens/module_screens.dart` (`_QuizzesScreenState._startQuiz`, `_showQuizPlayer`); `lib/state/synq_state.dart` (`quizzes`) | Real progress, attempts, quiz history, leaderboard, and challenge result APIs | Complete real quizzes/challenges; verify scores, timing, history, average, completion count, and ranking match Aiven. |
| Remove local demo-data fallbacks | **DONE:** Demo collections and `synq_demo_*` SharedPreferences persistence are removed. API failures now surface errors rather than fabricated records. | `lib/state/synq_state.dart` (`quizzes`, `discussions`, `materials`, `saveProfile`, `loadDemoProfile`); `lib/screens/module_screens.dart` (demo branches); `lib/screens/dashboard_screen.dart` (demo branch) | Stable live-data loading and explicit error/empty states | Force API failures and verify visible connection errors with no fake records; verify empty responses remain empty. |
| Make registration use the actual Render backend | **DONE:** `SynqState.register()` uses `SynqApi.register()` with configurable `SYNQ_API_URL`; production registration was previously verified against Render/Aiven. | `lib/screens/auth_screen.dart` (`_register`); `lib/state/synq_state.dart` (`register`); `lib/services/synq_api.dart` (`register`, `baseUrl`) | Verified public Render URL, CORS, registration/profile/session transaction | Register a new student through Flutter against Render/Aiven; verify profile/session creation, duplicate rejection, validation, and password hashing. |
| Make login use the actual Render backend | **DONE:** `SynqState.login()` uses `SynqApi.login()` and persists the returned session token; production login was previously verified. | `lib/screens/auth_screen.dart` (`_login`); `lib/state/synq_state.dart` (`login`); `lib/services/synq_api.dart` (`login`, `baseUrl`) | Verified public Render URL, CORS, JWT/session validation | Log in through Flutter against Render/Aiven; test correct credentials, invalid password, unknown email, protected-route rejection, and session persistence. |
| Ensure authenticated data comes from Aiven through the backend | **DONE:** Browser workflows used the deployed Render API and Aiven-backed records across dashboard, discovery, collaboration, quizzes, materials, discussions, progress, leaderboard, notifications, and profile. | `lib/state/synq_state.dart` (`refreshLiveData`, `_applyProfile`); `lib/screens/dashboard_screen.dart`; `lib/screens/module_screens.dart`; `lib/screens/collaboration_screens.dart`; `lib/services/synq_api.dart` | Stable Render API, Aiven connectivity, authenticated requests | Verified through real temporary student records and exact cleanup. |
| Display proper API connection errors instead of fake data | **PARTIAL:** Code and automated tests cover error/retry states, but production outage simulation remains unverified. | `lib/state/synq_state.dart` (`liveDataError`, `refreshLiveData`); `lib/screens/dashboard_screen.dart` (`_LiveDashboard`); `lib/screens/module_screens.dart` (`_liveDataStatus`) | Consistent API error contracts, retry behavior, no demo fallback | Simulate Render/Aiven outage; verify clear errors, retry controls, and no fabricated records or success messages. |
| Verify logout and session persistence | **PARTIAL:** Browser refresh restoration, logout, password change, and re-login were verified. Old-token rejection after revocation remains unverified. | `lib/state/synq_state.dart` (`restoreSession`, `signOut`); `lib/services/synq_api.dart` (`savedToken`, `clearToken`, `logout`); `lib/screens/module_screens.dart` (`_accountSettings`, `confirmSignOut`) | Working session table, revocation, secure token storage | Verify a captured pre-revocation token is rejected after password change or logout. |
| Verify dashboard loads real student information | **DONE:** Browser-verified dashboard name, metrics, quiz/discussion/material/activity data, challenge status, group count, and ranking matched live account responses. | `lib/screens/dashboard_screen.dart` (`DashboardScreen`, `_LiveDashboard`); `lib/state/synq_state.dart` (`_applyProfile`, `refreshLiveData`) | Real profile/progress/quiz/discussion/material/leaderboard APIs | Verified against temporary Render/Aiven records. |
| Verify all major application modules using real backend data | **DONE:** Registration/login, dashboard, discovery, connection request/acceptance, messaging/persistence, group creation/invitation/message, quiz completion/review, challenge completion/result, material upload/share/download authorization, discussion reply/vote/accept, notifications, progress, leaderboard, profile, and password change were exercised through Flutter. **PARTIAL:** Full module-by-module viewport coverage is still not complete at every breakpoint. | `lib/screens/synq_app.dart`; `lib/screens/module_screens.dart`; `lib/screens/collaboration_screens.dart`; `lib/screens/dashboard_screen.dart`; `lib/state/synq_state.dart`; `lib/services/synq_api.dart` | Stable Render backend, Aiven, real test accounts, working storage and CORS | Core workflows verified; responsive sweep completed at 1440, 820, 390x844, and 320x568 for the prioritized screens. |

### Preserved items

The following must not be removed during demo-mode removal:

- Legitimate predetermined starter quizzes in `lib/models/quiz_content.dart` and their database-backed quiz catalog behavior.
- Existing quiz questions, explanations, difficulty, timing, and published quiz content.
- Real student accounts, profiles, sessions, messages, connections, groups, materials, discussions, notifications, attempts, and progress records.
- Automated test fixtures and backend tests that verify real behavior.
- Existing collaboration features in `lib/screens/collaboration_screens.dart` and related API routes.
- Local development configuration and `localhost:3000` fallback for development builds.
- Existing API integrations, session storage, and CORS rules.
- QR-related database fields/tables retained for backward compatibility; no database cleanup is part of this task.

### Dependencies before removal can begin

1. The public Render backend URL must be stable and `/healthz` and `/api/health` must remain healthy.
2. Flutter release/debug configuration must support a verified `SYNQ_API_URL` without hardcoding production addresses.
3. Registration, login, session persistence, logout, and protected-route authorization must be verified on Render against Aiven.
4. Every live module must have deterministic loading, empty, error, and retry states.
5. A dedicated real test account and cleanup procedure must exist for interface-level verification.
6. Demo tests in `test/widget_test.dart` must be replaced by real-authentication and real-data tests; the existing test harness must support injected API clients.
7. Existing starter quiz data must be explicitly separated from demo-only quiz samples in code and tests.
8. Any production asset/storage dependency must be verified so material uploads and downloads continue to work after demo removal.

### Recommended implementation order

1. Add/confirm API-injected test fixtures and replace demo authentication tests with real login/register/session tests.
2. Remove `Continue in demo mode` and `SynqState.signIn()` from the auth flow.
3. Remove `demoMode` branches from session restoration, logout, profile, and account settings.
4. Remove demo-only SharedPreferences keys and local profile/avatar fallbacks.
5. Remove seeded demo discussions, materials, and hardcoded dashboard data.
6. Remove demo-only placeholder states from friends, progress, leaderboard, notifications, and discussions.
7. Replace demo quiz scoring with the existing live quiz/challenge API path while preserving starter quiz content.
8. Remove demo labels and UI branches from `SynqShell` and `SynqApp`.
9. Remove obsolete demo-only models/helpers and update tests.
10. Run full backend, Flutter, analyzer, release-build, Render health, and real-interface regression checks.

### Implementation status after the real-data removal pass

- **DONE:** Demo login, demo credentials, demo session creation, demo profile persistence, seeded discussions/materials, fake dashboard statistics, demo notifications, demo friends/progress/leaderboard states, demo labels, and demo-only quiz scoring have been removed.
- **DONE:** Starter quiz content remains available under the renamed `StarterQuizContent`/`starterQuizContent` definitions.
- **DONE:** Live registration, login, session token persistence, logout, and session revocation are covered by Flutter tests and verified against the deployed Render backend and Aiven.
- **DONE:** Live dashboard, profile, quiz, discussion, and module rendering use backend API responses in widget tests.
- **DONE:** The dashboard now includes real notifications, quiz challenges, and study groups from existing APIs, with loading/error/retry and empty states.
- **DONE:** Desktop, tablet, 390x844 mobile, and 320x568 mobile layouts were inspected. Registration, login, logout, session restoration, dashboard, discovery, connection request/acceptance, messaging/persistence, group creation/invitation/message, challenge creation/acceptance/submission/result, material upload/share, discussion create/reply/vote/accept, notifications, progress, leaderboard, profile editing, and password change were exercised through the live Flutter UI against Render/Aiven using two temporary accounts. Both accounts and all cascaded test records were deleted afterward.
- **DONE:** Backend tests passed 37/37, Flutter tests passed 15/15, Flutter analysis found no issues, the release build succeeded, Render `/healthz` and `/api/health` returned 200, and `git diff --check` passed.
- **DONE:** The 320px bottom navigation overflow was reproduced, fixed with equal-width targets and compact labels, and covered by a focused widget regression test. The 390x844 and 320x568 module sweeps reported no Flutter console errors.
- **UNVERIFIED:** Browser-native material download/save-dialog behavior could not be captured by Playwright. The authenticated download endpoint returned bytes identical to the uploaded PNG (SHA-256 match), and unauthenticated download returned 401.
- **BLOCKED:** Cloudflare R2 remains unavailable until bucket, endpoint, access key, and secret key are configured and verified. Local filesystem storage remains the supported development behavior.
- **NOT DONE:** Real-time messaging is not implemented; persistent polling/refetch messaging remains the supported behavior.
- **UNVERIFIED:** Production outage/retry behavior remains unverified because intentionally disrupting Render/Aiven is not safe. Full module-by-module viewport coverage at every breakpoint remains incomplete.

### Implemented next feature: live dashboard activity

- **DONE:** The dashboard now loads real notifications, quiz challenges, and study groups from existing authenticated APIs alongside progress, quizzes, discussions, materials, and leaderboard data.
- **DONE:** Each new section has real-data rendering, empty-state messaging, and shared dashboard loading/error/retry behavior.
- **Verification:** Widget tests use live-shaped API responses and verify notifications, challenge status, and group details; the production UI was also checked with real account data.
- **Not changed:** No backend endpoint, schema, or storage behavior was added for this feature.

### Implemented next improvement: compact mobile navigation

- **DONE:** `_MobileBottomNav` now allocates equal available width to every item instead of forcing five 72px targets into narrow viewports.
- **DONE:** Discussions and Collaboration use compact labels below 360px, and navigation items expose semantic labels for accessibility.
- **Verification:** A 320x568 widget regression test confirms the final target stays inside the viewport with no Flutter overflow exception. Browser verification at 390x844 and 320x568 reported no console errors.
- **Files:** `lib/widgets/synq_shell.dart`, `test/widget_test.dart`.

### Completion requirements

Demo mode removal is complete only when all of the following are verified through the Flutter interface and the deployed backend:

- Real student registration and login.
- Password validation and secure authentication.
- Session persistence after refresh/restart.
- Logout and session revocation.
- Real dashboard profile and statistics.
- Student discovery and connections.
- Direct messaging.
- Study groups and invitations.
- Quizzes and quiz challenges.
- Study materials and permissions.
- Discussions and notifications.
- Student progress and leaderboard.

No completion claim is valid based only on API route existence or automated endpoint tests. Each workflow must be exercised through Flutter against the actual Render backend and Aiven database, with real test records cleaned up afterward.
