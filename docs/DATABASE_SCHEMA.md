# TestPilot — SQLite Database Schema

Implementation: `lib/core/database/testpilot_database.dart` (`PRAGMA foreign_keys = ON`, schema version `1`).

## Tables

1. **`apps`** — `package_name` (PK), `app_name`, `version_name`, `version_code`, `min_sdk`, `file_path`, `file_size_bytes`, `is_installed`, `updated_at`.
2. **`sessions`** — `id` (PK), `package_name` (FK → `apps`), `objective`, `depth`, `categories_json`, `additional_instructions`, `environment`, `status`, `is_demo_mode`, `started_at`, `ended_at`.
3. **`test_scenarios`** — `id` (PK), `session_id` (FK → `sessions`), `name`, `priority`, `source`, `steps_json`.
4. **`test_cases`** — `id` (PK), `scenario_id` (FK → `test_scenarios`), `session_id` (FK → `sessions`), `title`, `expected_result`, `actual_result`, `status`.
5. **`screens`** — `id` (PK), `session_id` (FK → `sessions`), `screen_name`, `activity_name`, `first_seen_at`.
6. **`elements`** — `id` (PK), `session_id` (FK → `sessions`), `screen_id` (FK → `screens`), `resource_id`, `text_label`, `bounds`, `clickable`.
7. **`steps`** — `id` (PK), `session_id` (FK → `sessions`), `step_number`, `action`, `screen_name`, `status`, `timestamp_seconds`, `detail`, `screenshot_path`.
8. **`bugs`** — `id` (PK), `session_id` (FK → `sessions`), `title`, `description`, `severity`, `screen_name`, `reproduction_steps_json`, `expected_result`, `actual_result`, `screenshot_path`, `video_timestamp`, `confidence`, `verification_status`, `created_at`.
9. **`evidence`** — `id` (PK), `session_id` (FK → `sessions`), `bug_id` (FK → `bugs`), `kind`, `file_path`, `timestamp_seconds`, `caption`, `created_at`.
10. **`expectation_results`** — `id` (PK), `session_id` (FK → `sessions`), `rule_text`, `result_status`, `notes`.
11. **`a11y_issues`** — `id` (PK), `session_id` (FK → `sessions`), `screen_name`, `issue_type`, `description`, `severity`, `created_at`.

> **Security Rule:** Passwords and sensitive test credentials are stored exclusively in `FlutterSecureStorage` (Android Keystore) and are never persisted in SQLite.
