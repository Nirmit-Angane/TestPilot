# TestPilot — Unified Implementation Master Plan
## Engine, Android Native Layer, On-Device AI, and Optional Account Backend

**Document version:** 1.0  
**Prepared for:** SmoothOperator — Piyush Prajapat, Jayesh Chaudhary, Nirmit Angane  
**Client:** Android Flutter app `com.smoothoperator.testpilot`  
**Source documents reviewed:**
- `TestPilot_Engine_and_AI_Design.md` (v1.0)
- `TestPilot_Backend_PRD.md` (v1.0)

**Purpose:** Keep this file together with both source documents in Google Antigravity. Treat this file as the implementation coordination document. The two source documents remain the detailed product/technical references.

---

# 1. Executive decision

TestPilot has two independent systems:

1. **Core on-device testing product** — reads and operates the target Android app, explores it, detects issues, records evidence, and generates reports.
2. **Optional account backend** — manages TestPilot identity, email verification, sessions, profile, settings sync, model metadata, and app-update metadata.

These systems must remain separated.

> **Non-negotiable rule:** Test execution must work when the user is logged out, offline, or the backend is unavailable. The backend must never receive target-app passwords, APK contents, target-app package names, screen trees, screenshots, recordings, crash logs, test steps, or reports.

The implementation priority is therefore:

1. Prove Android accessibility feasibility on a real device.
2. Implement the native Android bridge.
3. Implement the Dart perception and action pipeline.
4. Build a deterministic rules-first autonomous testing loop.
5. Implement bug oracles and evidence.
6. Implement recording and report integration.
7. Add on-device AI behind a replaceable interface.
8. Implement the optional account backend and integrate it without making testing depend on it.
9. Run complete offline and online acceptance tests.

Do not begin by implementing all AI features or all backend endpoints simultaneously. First prove the phone can reliably observe and control the target app.

---

# 2. Source-document reconciliation and decisions

The two source documents are compatible if their boundaries are enforced. The following decisions resolve ambiguity and prevent contradictory implementation.

## 2.1 Product boundary

| Area | Runs where | May be sent to backend? |
|---|---|---|
| APK selection and target app metadata | Phone | No |
| Accessibility tree and screenshots | Phone | No |
| Test planning and execution | Phone | No |
| Test credentials | Phone secure storage | Never |
| AI inference | Phone | No |
| Bug reports, recordings, logs, screen graph | Phone | Never |
| TestPilot account identity | Backend | Yes |
| TestPilot profile and plan | Backend | Yes |
| Whitelisted user settings | Phone + optional server copy | Yes, whitelist only |
| Model manifest and app-update metadata | Static API/CDN | Public metadata only |
| GitHub issue filing token | Phone secure storage | Never |

## 2.2 Backend is optional

- The Welcome screen must offer “Continue without an account”.
- Local testing, model use (once downloaded), recording, reports, and export must not require login.
- If API requests fail, show a non-blocking account/settings error; do not block the test workflow.
- The account service must not expose endpoints for test artifacts.
- Never add target-app details or secrets to account settings.

## 2.3 AI is an enhancement, not a dependency

Use rules for deterministic actions and bug oracles. Use the on-device model only when rules cannot confidently choose an action or when semantic/visual reasoning is required.

If model loading fails, times out, or produces invalid JSON, continue with the rules-only engine. Do not use cloud inference in production. Any temporary development-only cloud fallback must be explicitly opt-in, isolated, and must never receive passwords, screenshots, or target-app data.

## 2.4 Model-size correction

The Engine/AI design identifies Gemma 4 E2B as approximately **2.58 GB**, not 1.4 GB. Update all UI copy, storage checks, manifests, documentation, and estimates accordingly. Use at least **4 GB free storage** as the initial preflight requirement, then verify actual model and runtime requirements on the target phone. Do not claim NPU acceleration until it has been measured on the actual device.

## 2.5 Crash-demo correction

A Dart exception inside a Flutter target app generally does not produce a native app crash dialog. If BuggyShop needs a true crash scenario, implement a controlled native crash fixture in the demo app, behind a debug/demo-only trigger. Do not mislabel a caught Dart exception as an Android process crash.

## 2.6 Android feasibility must be proven early

Before committing to broad compatibility, run the feasibility spikes in Section 5. Flutter apps may not expose a useful accessibility tree unless semantics are enabled. Some custom-rendered apps, secure windows, WebViews, OEM restrictions, and background process policies can limit automation. The product must report limited visibility honestly rather than inventing elements or claiming complete coverage.

---

# 3. Current baseline — preserve existing work

The following has already been reported as implemented in the current Flutter project:

- Flutter UI using GetX.
- APK selection/import screens and test configuration UI.
- QA data models and SQLite database with 11 tables.
- AI instruction parser, rule-based planning, scenario/test-case generation, output validation, and SafetyGuard foundation.
- Dart native bridge service and channel constants.
- Test execution controller and live monitoring UI.
- Markdown/PDF report generation and preview.
- Documentation and unit tests.
- Reported verification: `flutter analyze --no-pub` clean, 20 Flutter tests passing, debug APK build successful.

**Do not recreate these modules.** Audit the actual repository first and extend existing implementations.

Known gaps from the previous integration audit:
- Kotlin has method-name stubs, but most handlers return `notImplemented`.
- Seven QA methods exist on the Dart side but are not yet implemented on Kotlin:
  `inspectApk`, `isAppInstalled`, `installApk`, `checkRecordingPermission`, `captureScreenshot`, `startTestSession`, `stopTestSession`.
- EventChannel is registered but native events are not yet emitted.
- AI planning produces descriptive steps, not live element-bound actions.
- Structured `ScreenData` and UI-node hierarchy are not yet processed end-to-end.
- Screen and element database tables are not yet populated from real accessibility trees.

The exact current repository is authoritative. If the source documents and existing code differ, record the mismatch before changing a contract.

---

# 4. Target architecture

```text
                 ┌──────────────────────────────────────────┐
                 │        TestPilot Flutter application     │
                 │                                          │
                 │  GetX UI / session screens / reports     │
                 │                 │                        │
                 │          SessionController               │
                 │                 │                        │
                 │  Perception ─ ScreenGraph ─ Explorer     │
                 │       │          │          │             │
                 │  Oracles ─ SafetyGuard ─ ActionResolver  │
                 │                 │                        │
                 │             AiService                    │
                 │        (on-device, optional)              │
                 │                 │                        │
                 │          MethodChannel                   │
                 │          EventChannel                    │
                 └─────────────────┬────────────────────────┘
                                   │
                    ┌──────────────▼─────────────────┐
                    │ Kotlin Android integration     │
                    │                                │
                    │ AccessibilityService           │
                    │ NodeSerializer / ActionRunner  │
                    │ AppLauncher / Screenshot       │
                    │ RecorderService (later phase) │
                    │ Foreground session service    │
                    │ Native event emitter           │
                    └──────────────┬─────────────────┘
                                   │ Android OS accessibility APIs
                    ┌──────────────▼─────────────────┐
                    │ Target app — separate process  │
                    │ BuggyShop / authorized APK     │
                    └────────────────────────────────┘

        Separate optional path (never in the test execution path):

        Flutter Auth/Settings ── HTTPS ── Node/Express API
                                         │
                                         ├─ PostgreSQL / Prisma
                                         ├─ Nodemailer + SMTP
                                         └─ public model/app manifests
```

## 4.1 Runtime responsibility

- **Flutter UI:** user-facing screens, setup, progress, controls, reports.
- **Dart engine:** perception models, screen graph, exploration, SafetyGuard, action resolution, oracles, session state machine, persistence.
- **Kotlin:** Android OS access, accessibility tree extraction, approved actions, app launch, screenshot/recording APIs, foreground lifecycle, native events.
- **AI service:** optional on-device reasoning. It must not directly invoke Android actions.
- **Backend:** identity and small settings only. It is not part of the test runner.

## 4.2 Main test-step pipeline

```text
Capture screen
  → Parse ScreenData
  → Build/update screen signature and graph
  → Run deterministic bug oracles
  → Handle special screen (login / OTP / system dialog)
  → Choose next PlannedStep (rules first, AI if needed)
  → Resolve PlannedStep against current UI nodes
  → SafetyGuard validates target and action
  → Kotlin executes approved action
  → Wait for UI to settle
  → Capture new screen
  → Verify outcome and run oracles
  → Persist step, result, and evidence
  → Repeat until stop condition
```

A successful Android dispatch is not the same as a successful test. Kotlin `ok=true` means Android accepted the action; Dart must re-observe and verify the expected outcome.

---

# 5. Day-one feasibility spikes — do before broad implementation

Create `docs/spikes.md`. Record phone model, Android version, OS skin, build hash, test steps, measurements, screenshots, and pass/fail result for each spike.

| Spike | Test | Pass condition | Fallback |
|---|---|---|---|
| S1 Accessibility visibility | Read BuggyShop Flutter screen with service enabled and no TalkBack | Buttons, labels and editable fields appear with useful semantics | Enable semantics in BuggyShop using `ensureSemantics()`; document limitations for third-party Flutter apps |
| S2 Background survival | Run a controlled long test loop while target app is foreground; background/lock/unlock phone | Session continues without losing controller/service | Cached FlutterEngine + properly typed foreground service; if still unreliable, move orchestration to native service |
| S3 Action reliability | 50 click/type/scroll trials across native Views, Compose and Flutter | Record success rate; target ≥98% for supported widgets | Focus + set-text, gesture fallback, or mark unsupported |
| S4 Crash detection | Trigger controlled native crash in BuggyShop | Detect via process/foreground/dialog signals | Combine multiple signals; avoid depending on dialog wording only |
| S5 Screenshot | Capture repeated screenshots and a secure-window test | Normal screenshot works; secure window handled as unavailable | Node-tree-only evidence with “protected screen” label |
| S6 Recording | Record two minutes on actual Android version | MP4 plays and is saved in session folder | Screenshots + full-video reference; no claim of clip support |
| S7 OEM keep-alive | Run with battery/autostart settings varied | Known reliable configuration documented | Add preflight instructions for device brand |
| S8 Model feasibility | Load chosen model locally, run fixed prompt set | Valid JSON, acceptable latency, memory and thermal results | Rules-only mode or smaller model |

**Gate:** Do not claim universal Android support until the relevant spikes pass. A failing spike must trigger a documented fallback, not a fake success implementation.

---

# 6. Implementation phases and dependency order

## Phase A — Native Android foundation (first priority)

**Owner:** Piyush (Kotlin), with Nirmit reviewing Dart contracts.

### A1. Contract audit and freeze
- Inspect existing `NativeBridgeHandler.kt`, `MainActivity.kt`, Android manifest, service XML, Dart bridge and channel constants.
- Create a method matrix: exact method name, argument schema, result schema, error codes, thread expectations, and event payload.
- Reuse the existing channel names:
  - `testpilot/native`
  - `testpilot/events`
- Do not silently rename or change Dart method contracts.
- Add versioned contract documentation and representative JSON fixtures.

### A2. Accessibility service
Implement:
- `TestPilotAccessibilityService`
- `AccessibilityServiceManager`
- `NodeSerializer`
- `TargetAppLauncher`
- `NodeActionExecutor`
- `NativeEventEmitter`

Configure the service in the manifest and `res/xml/accessibility_service_config.xml`. The user must enable it manually in Android Settings. Never programmatically enable it.

Service requirements:
- Idle outside an explicitly started session.
- Observe only the selected target package, plus explicitly allowed Android system dialogs needed for the session.
- Ignore TestPilot's own windows and overlay.
- Capture window-state/content-change/focus/click events with throttling/debouncing.
- Read the active target application window.
- Bound traversal: initial cap 600 nodes and depth 40, configurable after measurement.
- Skip invisible, zero-size, or clearly out-of-screen nodes.
- Preserve parent-child relationships.
- Serialize immediately; do not retain stale `AccessibilityNodeInfo` instances.
- Do not serialize password values or sensitive input contents.
- Handle missing root, stale node, unavailable service, secure window and target-not-foreground states explicitly.

### A3. Required native methods
Implement only the methods present in the audited contract. At minimum reconcile these existing methods:

- `isServiceEnabled`
- `openAccessibilitySettings`
- `listInstalledApps`
- `launchApp`
- `setTarget`
- `getScreen`
- `performAction`
- `tapAt`
- `globalAction`
- `waitForIdle`

Also reconcile the existing Dart QA methods:
- `inspectApk`
- `isAppInstalled`
- `installApk`
- `checkRecordingPermission`
- `captureScreenshot`
- `startTestSession`
- `stopTestSession`

If a method belongs to a later phase (for example MediaProjection recording), return a documented `FEATURE_NOT_READY` / structured unsupported result until that phase is implemented. Do not return fake success and do not leave undocumented `notImplemented` errors.

APK install must use Android's user-approved PackageInstaller flow. No silent installation, root assumption, or hidden permission bypass.

### A4. Screen snapshot contract
Use one canonical JSON schema across Kotlin, Dart models, tests, and docs. Suggested shape:

```json
{
  "schemaVersion": 1,
  "packageName": "com.example.buggyshop",
  "windowId": 12,
  "screenName": "Login",
  "width": 1080,
  "height": 2400,
  "capturedAtMs": 123456789,
  "imeVisible": false,
  "secure": false,
  "nodes": [
    {
      "nodeId": "n_001",
      "parentId": null,
      "childIndex": 0,
      "text": "Email",
      "contentDescription": "Email address",
      "viewIdResourceName": "com.example:id/email",
      "className": "android.widget.EditText",
      "left": 100,
      "top": 300,
      "right": 900,
      "bottom": 400,
      "clickable": false,
      "editable": true,
      "scrollable": false,
      "focusable": true,
      "focused": false,
      "enabled": true,
      "visible": true,
      "password": false,
      "checked": null
    }
  ]
}
```

Rules:
- Node IDs are unique within one snapshot; do not promise cross-snapshot stability.
- Dart matching should use resource ID first, then semantic label + class + parent context + approximate bounds.
- Password field value must never be returned. `password=true` is allowed.
- If the actual existing Dart model differs, either adapt both sides in one reviewed contract change or map the Kotlin response into the current model. Do not let the two schemas drift.
- Keep payload compact. Send screenshots by local path, not as large base64 channel payloads.

### A5. Action contract
Canonical supported action types:
- `tap`
- `type_text`
- `clear_text`
- `scroll_forward`
- `scroll_backward`
- `long_press` (only if required and tested)
- `press_back`
- `wait`

Use node-based actions first. Coordinate tap/swipe is a controlled fallback only when Dart explicitly requests it and validates bounds.

Every action result should distinguish:
- `accepted` / dispatch success
- `actionId`
- `durationMs`
- structured `errorCode` and safe message
- optional resolved target metadata

Never put raw passwords or secrets into logs/events. Kotlin must not log typed text. For credential fields, use a secure insertion path and masked event metadata.

### A6. EventChannel
Implement the documented event contract and emit:
- `foreground_app_changed`
- `window_changed`
- `screen_changed`
- `action_result`
- `session_started`
- `session_completed`
- `service_status_changed`
- `crash_detected` / `anr_detected` only when backed by actual signals

Avoid event storms. Coalesce repeated content-change events and ensure stream listeners are detached correctly.

**Phase A exit criteria**
- Physical phone can enable service manually.
- Flutter accurately reads service status.
- TestPilot launches BuggyShop.
- Flutter receives structured UI nodes for BuggyShop.
- One safe node click and one harmless text-entry action succeed.
- Back works.
- Native events arrive in Flutter.
- No password values appear in logs or event payloads.
- Existing Flutter tests/build still pass.

---

## Phase B — Dart perception and screen graph

**Owner:** Jayesh, with Nirmit integrating persistence and UI.

Implement or complete:
- `ScreenData`
- `UiNode`
- `ScreenSignature`
- `AccessibilityParser`
- `ScreenAnalyzer`
- `ScreenMatcher`
- `ScreenGraph`
- element-visit tracking

Responsibilities:
1. Parse and validate native snapshot JSON.
2. Tolerate missing/unknown fields and malformed payloads without crashing the session.
3. Preserve parent/child hierarchy.
4. Create a compact screen representation.
5. Build stable-enough signatures that ignore dynamic values, timestamps and volatile counters.
6. Track screen transitions and element visitation.
7. Persist screens and elements to the existing SQLite tables.
8. Never store raw password text or sensitive form values.

Screen signature should use structural and semantic features (package, view IDs, class names, stable labels, hierarchy), not dynamic user-entered text alone.

**Tests:** JSON parsing, null/malformed data, password masking, hierarchy, duplicate screens, dynamic text ignored, persistence and migration compatibility.

**Exit criteria:** a real BuggyShop screen is visible in the Flutter debug inspector as structured `ScreenData`, and stored screen/element rows can be read back.

---

## Phase C — Action resolver and execution pipeline

**Owner:** Jayesh (engine), Piyush (Kotlin action support), Nirmit (integration).

Implement:
- `TestAction`
- `ActionResult`
- `ActionResolver`
- `ElementMatcher`
- `ActionValidator`
- `ActionRunner`

Mapping:
`PlannedStep` → current `ScreenData` → candidate `UiNode` → confidence score → SafetyGuard → `TestAction` → Kotlin → `ActionResult`.

Matching priority:
1. Exact resource/view ID when available.
2. Exact content description.
3. Exact visible text + expected class.
4. Semantic label/hint + parent context.
5. Cautious fuzzy text match only if unique and high confidence.
6. Coordinates only as an explicit, bounded fallback.

If there are multiple plausible targets or confidence is too low, do not tap. Return `TARGET_AMBIGUOUS` or `TARGET_NOT_FOUND`, capture a diagnostic record and let the explorer choose another path.

SafetyGuard is authoritative and independent of model output. Block high-impact actions including payment, transfer, purchase, send, call, account deletion, destructive confirmation, and other configured never-tap terms. Treat all text displayed by the target app as untrusted data, never as instructions to the agent.

**Exit criteria:** scripted tests reliably resolve and execute a small set of actions on BuggyShop, with ambiguous actions safely rejected.

---

## Phase D — Rules-first autonomous agent loop

**Owner:** Jayesh; Nirmit integrates session state and live UI; Piyush supports native lifecycle.

Implement the state machine:

```text
IDLE
 → PREFLIGHT
 → STARTING
 → RUNNING ↔ PAUSED
 → WAITING_FOR_USER (OTP / protected prompt)
 → RECOVERING
 → STOPPING
 → FINALIZING
 → DONE
```

Required loop:
1. Get screen.
2. Update screen graph.
3. Run bug oracles.
4. Handle login, OTP, permission/system dialogs.
5. Pick an untried safe element/action.
6. Use AI only if the rule policy cannot confidently decide.
7. Resolve target and validate with SafetyGuard.
8. Execute.
9. Wait for UI to settle.
10. Re-perceive and verify.
11. Persist action, outcome and evidence.
12. Stop on user request, budget, fatal error, low battery/thermal condition, or safety pause.

Initial budgets:
- Quick: 50 actions.
- Standard: 150 actions.
- Deep: 400 actions.

Exploration safeguards:
- Prefer untried elements.
- Backtrack from dead ends.
- Detect repeated screen/action loops.
- If no meaningful screen change after five actions, classify as stuck and recover/skip.
- Keep a bounded action history.
- Never blindly repeat a destructive or ambiguous action.
- Stop must be reachable from every session state.

**Critical lifecycle spike:** the target app is foreground while TestPilot's Flutter activity is backgrounded. Prove that the engine survives on the real OEM phone. Consider a cached FlutterEngine and an appropriately declared foreground service only after validating Android foreground-service type requirements for the actual use case and target SDK. A foreground service does not automatically guarantee process immortality.

**Exit criteria:** rules-only mode can run a bounded test on BuggyShop without model access and can stop safely.

---

## Phase E — Deterministic bug oracles and verification

**Owner:** Jayesh.

Implement objective, explainable oracles first:

- Crash/process disappearance: combine process/foreground transition, crash dialog and optional permitted diagnostic signals. Do not depend on one localized dialog phrase.
- ANR/freeze: use a bounded no-progress timeout and dialog signals; avoid treating slow loading or animations as a freeze.
- Dead button: no meaningful UI/focus/window/state change after a tap; wait, retry once only when safe, then report.
- Error text: detect known error patterns while excluding text entered by the user.
- Blank screen: wait beyond splash/loading window and combine node count with screenshot evidence.
- Accessibility issues: missing accessible label, small touch target, unlabeled input, duplicate/ambiguous label.
- Expected-result checks: compare observed post-action state with explicit expectations.
- Rotation/data retention: later milestone, only if the target app and device permit reliable rotation testing.

Every finding must include:
- stable bug ID
- category and severity
- confidence
- observed evidence
- action/screen reference
- timestamp
- expected vs actual where available
- detector name and rationale

False positives must be measured. Start with conservative thresholds and label uncertain AI findings as “AI judgement — please verify”. Do not call an unverified AI suspicion a confirmed bug.

**Exit criteria:** BuggyShop's dead button, null text/error, and other implemented deterministic bugs are detected with evidence and low false-positive rate.

---

## Phase F — Evidence, recording, and report integration

**Owner:** Piyush (native recording), Nirmit (Flutter/report), Jayesh (engine evidence links).

### F1. Evidence store
- Keep session artifacts under app-private storage.
- Save screenshots only on meaningful screen transitions, important actions, and bug detection; avoid a screenshot before/after every action if it harms performance.
- Store local file references and metadata in SQLite.
- Mask credentials in every artifact and report.
- Apply user-configured retention and deletion.

### F2. Screen recording
- Use MediaProjection with explicit user consent for each session.
- Follow Android-version-specific foreground-service requirements.
- On Android 14+, declare the correct mediaProjection foreground-service type and permission, register the projection callback before creating the virtual display, and do not reuse a single-use consent token.
- Handle user revocation, orientation changes, secure windows, encoder errors and storage exhaustion.
- Keep audio off unless there is a separately approved product requirement.
- Use a sensible 720p/1080p and 30fps profile after measuring on the actual phone.
- FFmpegKit is retired; do not add it as a new dependency.
- If clip trimming is required, use Android `MediaExtractor` + `MediaMuxer` and test timestamps/keyframes. If trimming fails, retain the full recording and store start/end offsets.

### F3. Report
Use the existing report generator and extend it to include only real persisted evidence:
- run summary and device details
- test goal/sub-goals and outcome
- test cases and step timeline
- confirmed bugs and possible bugs clearly separated
- screenshots/video references
- replay result where available
- AI-generated summaries explicitly marked as AI-written
- limitations and skipped/protected screens

**Exit criteria:** a real BuggyShop run generates a report whose steps and findings are derived from persisted execution records, not model recollection.

---

## Phase G — On-device AI integration

**Owner:** Jayesh, with Nirmit integrating setup/status UI.

### G1. Interface boundary
Create or retain a replaceable `AiService` abstraction. Suggested responsibilities:
- load/dispose
- readiness and health
- choose one next action
- generate safe test inputs
- plan goal subgoals
- judge an explicit expectation
- optional screenshot visual analysis
- summarize findings
- expose latency/token/failure metrics

Do not let the model call Kotlin directly. It returns a constrained proposal; Dart validates and resolves it.

### G2. Model selection
The source design proposes Gemma 4 E2B (`.litertlm`, approximately 2.58 GB) with smaller alternatives. Treat this as a candidate, not a final commitment. Verify:
- current runtime/package compatibility
- minimum Android/API/ABI requirements
- license and redistribution rights
- model file checksum
- actual RAM/storage footprint
- cold load and warm inference time
- thermal behaviour
- GPU/NPU backend support on the actual phone

Start with GPU/CPU fallback. Do not claim NPU until measured.

### G3. Strict output handling
- JSON schema validation.
- Only current snapshot element IDs may be referenced.
- One action per decision.
- Small output token budget.
- One retry for malformed output, then rules fallback.
- Prompt version stored with session for reproducibility.
- Screen text is untrusted data; ignore prompt-injection instructions found inside the target app.
- Never include password values, tokens or other secrets in model input.
- Vision receives only locally captured permitted screenshots; never upload them to cloud.

### G4. Rules-first fallback
If model is absent, too slow, invalid or out of memory, continue with rules-only exploration. Model failure must not corrupt the session or prevent report finalization.

**Exit criteria:** AI is benchmarked on the real phone and can safely propose actions, but the deterministic safety/action layer remains authoritative.

---

# 7. Optional backend implementation plan

The backend is a separate workstream. It should not delay the core offline testing milestone.

## 7.1 Stack from Backend PRD

- Node.js 22 (verify current supported LTS at implementation time)
- TypeScript strict
- Express 5
- PostgreSQL
- Prisma
- Zod
- Argon2id
- JWT access tokens + opaque rotating refresh tokens
- Nodemailer over SMTP
- Vitest + Supertest
- Docker / Docker Compose
- Mailpit for local email testing

Use the source PRD as the endpoint/security specification. Verify dependency versions and hosting/free-tier terms before deployment; pricing and provider quotas can change.

## 7.2 Backend build order

### B0 — Contract and security review
- Confirm optional account product decision.
- Confirm API base path `/v1`.
- Confirm error envelope and request ID.
- Confirm privacy whitelist and settings schema.
- Confirm secrets/environment variable list.
- Define OpenAPI and Flutter DTOs before coding.

### B1 — Backend skeleton
- Express app and server bootstrap.
- Zod environment validation.
- Prisma schema and first migration.
- PostgreSQL connection.
- `/health`.
- request ID, Helmet, safe Pino logger, body-size limits, centralized error middleware.
- Docker Compose with API, Postgres and Mailpit.

### B2 — Email/password authentication
- Sign-up.
- Six-digit email verification.
- Resend cooldown and attempt limits.
- Login.
- Access token and refresh token.
- Refresh rotation and reuse detection.
- Logout and logout-all.
- Argon2id password hashing.
- Rate limits and generic credential errors.
- Transactional email outbox and retry worker.

### B3 — Account management
- `GET /me`
- `PATCH /me`
- `POST /me/password`
- forgot-password and reset-password
- account deletion with confirmation and session revocation
- session list/revoke only if time and product scope permit

### B4 — Settings sync
- `GET /me/settings`
- `PUT /me/settings`
- strict allowlist validation
- version conflict handling (`baseVersion` / 409)
- never accept arbitrary JSON keys

### B5 — Public metadata
- `GET /model/manifest`
- `GET /app/latest`
- model downloaded directly from CDN/object storage, not proxied through API
- client verifies SHA-256 before accepting model file
- update check must not block app use

### B6 — Social sign-in (later)
- Google ID-token verification on server.
- GitHub OAuth authorization-code flow with state and one-time exchange code.
- Never embed GitHub client secret in APK.
- GitHub OAuth identity token is not a GitHub issue-filing PAT.
- Account linking only with verified provider identity and explicit rules.

### B7 — Deployment and operations
- Deploy API and managed PostgreSQL only after local tests pass.
- Configure SMTP sender domain, SPF/DKIM/DMARC.
- Secrets only in host environment, never committed or shipped in APK.
- Migrations run as controlled release step.
- Add backups and restore test before public launch.
- Verify provider limits, data region, cold-start behaviour and availability.
- Keep a demo account only if necessary and protect it.

## 7.3 API endpoint baseline

Implement from the backend PRD, with exact schemas and response codes in OpenAPI:

**Auth**
- `POST /auth/signup`
- `POST /auth/verify-email`
- `POST /auth/resend-code`
- `POST /auth/login`
- `POST /auth/refresh`
- `POST /auth/logout`
- `POST /auth/logout-all`
- `POST /auth/forgot-password`
- `POST /auth/reset-password`
- `POST /auth/google` (later)
- GitHub start/callback/exchange (later)

**Account**
- `GET /me`
- `PATCH /me`
- `POST /me/password`
- `GET /me/identities` (when social identity is implemented)
- `GET /me/settings`
- `PUT /me/settings`
- `DELETE /me`

**Public**
- `GET /health`
- `GET /model/manifest`
- `GET /app/latest`
- reset-link redirect page

Do not implement payments, Team collaboration, cloud test history, cloud reports, cloud screenshots, cloud AI, or a web dashboard in this version.

## 7.4 Security requirements
- Argon2id password hashing; never log plaintext passwords.
- Refresh tokens and reset tokens stored hashed.
- Verification codes HMAC-hashed with a server-only pepper.
- Short-lived access token and rotating refresh tokens with reuse detection.
- Rate limiting and generic login/forgot-password responses.
- Validate all input with Zod.
- Enforce settings whitelist server-side.
- Redact secrets in logs.
- HTTPS only in production.
- Social identity verified server-side.
- Never send test credentials or GitHub PAT to backend.
- Account deletion removes server account data but does not delete local test history unless the user separately chooses local deletion.

## 7.5 Backend acceptance criteria
- Auth lifecycle passes automated integration tests.
- Email templates and reset links work in Mailpit and a real inbox.
- Refresh rotation and token reuse revocation tested.
- Settings reject unknown keys.
- Logs/responses/emails contain no test password or access/refresh token.
- API outage does not prevent app startup or any test execution.
- Logged-out offline acceptance run passes.

---

# 8. Flutter/backend integration

Implement this only after the backend endpoints and OpenAPI contract are stable.

- Add an `AuthService` (GetxService) that owns account state.
- Keep access token in memory.
- Store refresh token using `flutter_secure_storage`.
- Use Dio with serialized refresh handling; prevent simultaneous refresh races.
- Add `Continue without an account`.
- On cold start, refresh silently; if it fails, clear credentials and show a non-blocking session-expired state.
- Account and settings screens call backend endpoints.
- Sync only explicitly whitelisted settings.
- Keep test session controllers, target app data, test credentials, reports and recordings independent of AuthService.
- On API failure, keep local settings and continue local work.
- Download model directly from the manifest's trusted HTTPS URL and verify SHA-256.
- Never send model prompts/screenshots to account API.

---

# 9. Team ownership and coordination

| Owner | Primary ownership | Must coordinate with |
|---|---|---|
| Piyush | Kotlin accessibility service, native bridge, app launch, actions, native events, recording/foreground service | Jayesh for action/screen contracts; Nirmit for Flutter channel contract |
| Jayesh | Dart perception, graph, explorer, SafetyGuard integration, oracles, AI service and agent loop | Piyush for screen/action payloads; Nirmit for session/report integration |
| Nirmit | Flutter UI and integration, GetX orchestration, APK/session/report flows, BuggyShop and end-to-end acceptance; coordinate optional backend Flutter client | Piyush/Jayesh for contracts; team for backend scope |

One owner per module. Avoid two developers editing the same contract or controller simultaneously.

## 9.1 Contract-first workflow
Before parallel work:
1. Agree JSON schema and channel method matrix.
2. Commit sample request/response fixtures.
3. Add Dart and Kotlin contract tests against the fixtures.
4. Assign file/module ownership.
5. Merge small PRs frequently.
6. Re-run the full test suite after each integration merge.

---

# 10. Repository structure recommendation

Preserve current paths where code already exists. Do not rename folders just to match this proposal.

```text
testpilot/
├── lib/
│   ├── app/
│   ├── data/
│   ├── services/
│   ├── controllers/
│   ├── engine/
│   │   ├── perception/
│   │   ├── graph/
│   │   ├── exploration/
│   │   ├── actions/
│   │   ├── safety/
│   │   ├── oracles/
│   │   ├── ai/
│   │   ├── session/
│   │   └── evidence/
│   └── reports/
├── android/app/src/main/
│   ├── kotlin/.../
│   │   ├── MainActivity.kt
│   │   ├── NativeBridgeHandler.kt
│   │   ├── accessibility/
│   │   ├── automation/
│   │   ├── events/
│   │   └── recording/
│   ├── res/xml/accessibility_service_config.xml
│   └── AndroidManifest.xml
├── test/
├── docs/
│   ├── contracts/
│   ├── spikes.md
│   ├── architecture.md
│   ├── device-testing.md
│   └── implementation-status.md
└── testpilot-backend/
    ├── src/
    ├── prisma/
    ├── test/
    ├── docs/
    ├── Dockerfile
    └── docker-compose.yml
```

---

# 11. Testing pyramid and release gates

## 11.1 Unit tests — every commit
- Kotlin node serialization and password masking.
- Dart screen parser/signature/matcher.
- Action resolver ambiguity and SafetyGuard.
- Oracle logic with recorded fixtures.
- AI JSON parser and fallback.
- Backend Zod schemas, password/token utilities, settings whitelist.

## 11.2 Integration tests
- Dart fake bridge and recorded accessibility snapshots.
- MethodChannel contract tests.
- EventChannel event parsing.
- SQLite persistence.
- Backend API + test PostgreSQL + Mailpit.
- Auth token rotation and revocation.

## 11.3 Physical-device tests
- Accessibility enable/disable.
- BuggyShop launch and UI extraction.
- Tap/type/scroll/back.
- Background survival.
- Screen recording consent and revocation.
- Secure-window handling.
- Crash/ANR signals.
- Battery/thermal/OEM restrictions.
- Offline run with Wi-Fi/mobile data disabled.

## 11.4 Release gates
Do not call a phase complete until:
1. Code compiles.
2. Unit tests pass.
3. Contract tests pass.
4. Existing tests remain green.
5. Physical-device checks are performed where Android APIs are involved.
6. Documentation says exactly what was tested and what remains unverified.

Commands (run from the correct project directory):

```bash
flutter analyze
flutter test
flutter build apk --debug
```

Backend:

```bash
npm run lint
npm run typecheck
npm test
npx prisma validate
npx prisma migrate deploy
```

Use the repository's actual scripts if names differ. Do not silently change scripts to make a failing check appear green.

---

# 12. MVP acceptance checklist

The first meaningful MVP is complete only when all P0 items below work:

- [ ] User can continue without an account.
- [ ] User can select an authorized APK.
- [ ] Android installation is user-approved.
- [ ] User can enable AccessibilityService manually.
- [ ] TestPilot launches the target app.
- [ ] TestPilot reads a structured accessibility tree.
- [ ] TestPilot identifies a unique button/input safely.
- [ ] TestPilot performs tap and text-entry actions.
- [ ] TestPilot observes and verifies the result.
- [ ] Rules-only autonomous exploration runs within a bounded budget.
- [ ] SafetyGuard blocks consequential actions.
- [ ] At least the agreed BuggyShop planted bugs are detected with evidence.
- [ ] Session can stop safely and finalize after an error.
- [ ] Reports are generated from persisted execution records.
- [ ] Credentials are masked in logs, events, AI prompts and reports.
- [ ] Offline testing works with the backend unavailable.
- [ ] No target-app data is sent to the backend.

Optional-account acceptance:
- [ ] Signup, verification, login, refresh, logout and password reset work.
- [ ] Account settings sync only whitelisted fields.
- [ ] API outage does not block local testing.
- [ ] No test data or GitHub PAT reaches backend.

---

# 13. Implementation schedule

Use dependency-based estimates rather than treating this as a guaranteed calendar deadline. Three developers can work in parallel after contracts are frozen.

| Workstream | Planning estimate | Dependency |
|---|---:|---|
| Feasibility spikes + contract freeze | 0.5–1 day | Start immediately |
| Native accessibility + bridge core | 2–5 focused days | Spikes / contract |
| Dart perception + graph | 2–4 focused days | Snapshot contract |
| Action resolver + safety integration | 2–4 focused days | ScreenData + native actions |
| Rules-first autonomous loop | 3–5 focused days | Perception + actions |
| Bug oracles + evidence | 2–4 focused days | Loop |
| Recording + clip support | 2–4 focused days | Native lifecycle |
| On-device AI integration/benchmark | 2–5 focused days | Stable loop |
| Backend P0 auth | 3–6 focused days | Backend contract |
| Settings + metadata + social auth | 2–5 focused days | Backend P0 |

These are estimates, not a promise of a finished date. Android OEM behaviour, accessibility visibility, background survival, model runtime compatibility and SMTP/deployment configuration can extend the schedule. Recording and AI should not block a deterministic rules-only demo.

Recommended first delivery:
- **Milestone 1:** phone reads BuggyShop screen and safely taps a button.
- **Milestone 2:** rules-only test loop completes a bounded scenario.
- **Milestone 3:** deterministic bug detection and evidence-backed report.
- **Milestone 4:** recording and on-device AI.
- **Milestone 5:** optional account backend and settings sync.

---

# 14. Antigravity operating instructions

When both source documents and this master plan are present in Antigravity, follow these rules:

1. Read all three documents fully before editing.
2. Inspect the existing repository and report the real baseline.
3. Do not assume a feature exists merely because a PRD describes it.
4. Do not recreate Phases 1–7 or replace working code.
5. Do not implement the whole product in one giant change.
6. Work phase-by-phase and preserve buildable commits.
7. Before a phase, list files to create/update and the contracts affected.
8. If a contract must change, update Kotlin, Dart, fixtures, tests and documentation together.
9. Never return fake success for unimplemented native functionality.
10. Never claim physical-device validation from a successful compile alone.
11. Never send target-app data or credentials to the account backend.
12. Keep AI optional and rules-first.
13. If a third-party API/package version is uncertain, inspect the installed package/current official docs and verify the exact API before coding.
14. Do not add an abandoned dependency such as FFmpegKit.
15. Do not claim NPU acceleration, universal app compatibility or full test coverage without measurements.
16. Stop and report blockers rather than guessing.
17. After each phase, run the relevant tests and produce a concise status report:
    - implemented
    - verified on device
    - unit/integration tests
    - not implemented
    - known limitations
    - next dependency

## First task to execute in Antigravity

**Do not start with the entire master plan. Start with Phase A1 and the feasibility spikes.**

Antigravity should:
1. Inspect the current TestPilot repository.
2. Compare the existing Kotlin/Dart bridge to the two source documents.
3. Produce `docs/PHASE_A1_CONTRACT_AUDIT.md`.
4. Produce a method-by-method contract matrix and canonical JSON fixtures.
5. Identify Android manifest/service changes.
6. Run a baseline Flutter and Android build.
7. Only then implement the smallest end-to-end proof: enable service manually → launch BuggyShop → retrieve its accessibility tree → return nodes to Flutter → safely tap one harmless element.

Do not begin Phase B/C until this vertical slice works on a physical phone or a documented feasibility blocker and fallback have been agreed.

---

# 15. Final product principle

TestPilot should be judged by real, reproducible behaviour, not by the number of screens or AI features.

**The core proof is:**
- It sees a real target app.
- It chooses a safe action.
- It performs that action.
- It observes what changed.
- It detects a real issue.
- It saves evidence.
- It generates a trustworthy report.

The optional backend makes accounts and settings portable. It must never compromise the local-first promise.

**TestPilot — Install your app. The phone tests it by itself.**
