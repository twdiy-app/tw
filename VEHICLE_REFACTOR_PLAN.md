# Vehicle state and client-generated IDs

Refactor the Torque Wrench repository at `/Users/f3ath/project/tw`. Make Vehicle the ownership boundary for app state and refreshes, keep the server focused on CRUD and domain validation, and support validated client-generated IDs.

## Work one slice at a time

Start with slice 1. On subsequent sessions, read this file and its review log first. Implement only the current approved slice. Verify it, update this file, summarize the changes, then end your turn and wait for explicit approval before starting the next slice. A review request or question does not authorize the next slice. If review calls for fixes, stay on the current slice and verify again.

Before editing, read applicable `AGENTS.md` files, check the working tree, and inspect the entry points and tests for the current slice. Preserve existing user changes. Keep each diff easy to review and the system functional after every slice. If a slice is too large, split it at a working boundary, record the revised split here, and stop for review after the first part. Keep unrelated cleanup out of the diff.

Establish a relevant baseline. After editing, format changed files and run focused tests and analysis for affected packages. Drive server use-case tests through `TwApiClient`. The root Makefile has verification targets. Server use-case tests require PostgreSQL, which can be started with `make db-start`. Run `make analyze`, `make format-check`, and `make test` at the final review gate.

## Track progress in this file

Use this file as the implementation brief and progress tracker. Keep the current slice and checklist up to date. Before ending each implementation turn, append a dated review entry with the slice number, what changed, exact verification commands and results, any blockers or unverified behavior, and the next proposed action.

Use the statuses **pending**, **in progress**, **awaiting review**, **approved**, and **blocked**. Mark a verified slice **awaiting review** when you hand it back. Check its box and mark it **approved** only after explicit approval. If verification is blocked, record the reason and stop on that slice. Keep any changes to the plan visible in this file so another session can resume from it.

**Current slice** — 9, pending.

- [x] 1. Vehicle create API (**approved**)
- [x] 2. Schedule create API (**approved**)
- [x] 3. Service create API (**approved**)
- [x] 4. Operation create API (**approved**)
- [x] 5. Vehicle form IDs (**approved**)
- [x] 6. Schedule form IDs (**approved**)
- [x] 7. Service form IDs (**approved**)
- [x] 8. Operation form IDs (**approved**)
- [ ] 9. Vehicle store pilot with schedules
- [ ] 10. Service flow
- [ ] 11. Operation flow and schedule picker
- [ ] 12. Vehicle and garage flow
- [ ] 13. Schedule read projection

## Design to preserve

- Vehicle owns `manufactureDate` and `mileageUnit`. Schedule owns its intervals. Service owns its performed date and odometer. ServiceOperation owns the link between a service and a schedule.
- Keep the existing CRUD resources and database tables. Preserve tenant isolation, parent checks, same-vehicle constraints, archive rules, service date and odometer validation, and deletion behavior.
- PostgreSQL already derives `last_service` from linked operations. Preserve its ranking exactly (`date DESC, odometer DESC, created_at DESC, id DESC`). Keep that read available without requiring the app to load full service history.
- Start with server-confirmed writes and store-owned refetches. Defer denormalization, optimistic writes, automatic replay, and transactional multi-record creation.
- Use `ResourceId` from the shared package to generate and validate vehicle, schedule, service, and operation IDs.

## Slices in order

### 1. Add explicit IDs for vehicle creation end to end

Add an optional `id` to `TwApiClient.createVehicle` in `shared/lib/src/api/client/tw_api_client.dart`. Use the authenticated client's `RoutingClient.create`, which builds a `Resource` and sends `data.id`, when an ID is supplied. Use `RoutingClient.createNew` when the server should assign the ID.

On the server, preserve a supplied ID and generate a UUID v4 when the ID is omitted. Use `Uuid.isValidUUID` and check the version digit to validate explicit hyphenated UUID v4 IDs before PostgreSQL casts. Accept lowercase, uppercase, and mixed-case input and return the lowercase ID from PostgreSQL. Return `400` for invalid input. Let the database arbitrate concurrent inserts and return a generic `409` for uniqueness violations on the target table during creation.

Verify an omitted ID, a persisted explicit ID in both cases, a malformed ID, and a duplicate ID with different casing. Include a cross-tenant duplicate and verify that the existing record remains inaccessible.

### 2. Add explicit IDs for schedule creation

Reuse the vehicle slice's transport and UUID v4 validation for both explicit schedule IDs and vehicle relationship IDs before PostgreSQL casts. Preserve `404` for valid v4 IDs that refer to missing or foreign parents. Run the schedule use-case tests.

### 3. Add explicit IDs for service creation

Apply the same contract and preserve parent, date, and odometer validation. Run the service use-case tests.

### 4. Add explicit IDs for operation creation

Cover free-form and schedule-linked operations. Preserve the existing rule against a second operation for the same service and schedule. Verify the complete create-and-list flow with explicit IDs at all four levels. Keep session creation on its existing path.

### 5–8. Generate IDs in app forms

Migrate vehicle, schedule, service, then operation, with a separate review for each form. Update only the relevant form, repository contract, backend adapter, and test stub per slice. Generate one UUID per new draft and reuse it after a failed submission. Edits keep the existing ID. Both operation creation paths share the same draft ID. Keep the submission guard and existing navigation.

A retry after a lost response may return `409` if the first write committed. Keep the draft ID, surface the conflict, and refresh the owning collection so the user can check the outcome. Continue treating the response as a conflict. The compatible server must be available before explicit IDs are enabled in the app.

### 9. Pilot the vehicle-scoped store with schedules

Add a store owned by the authenticated app session, keyed by vehicle ID. Keep repos as transport adapters. Move schedule list loading, retries, form mutations, and deletes together so this flow has one refresh owner. Refetch active views after confirmed writes and mark inactive loaded views stale until revisited. Keep loading lazy, guard against out-of-order responses, and discard state and late results on logout. Remove the schedule screen's navigation-triggered reload once its replacement works. Verify error, retry, empty, and two-vehicle behavior.

### 10. Move the service flow behind the store

Invalidate the vehicle's service list after service writes. Date or odometer edits and deletions also invalidate the schedule history projection. Preserve service creation followed by navigation to operations. Verify that deleting the winning service reveals the previous winner.

### 11. Move the operation flow and schedule picker behind the store

Refresh the affected service's operation list and invalidate its vehicle's service cards and schedule history. Verify that moving an operation from schedule A to B updates both summaries. Reuse store-owned schedules in the picker and preserve archived-option filtering. Keep the dedicated operation read so opening an operation screen can load only that service's operations. Remove obsolete navigation callbacks once their replacements are wired.

### 12. Move vehicle and garage mutations behind the store

Resolve current vehicle metadata by ID where dependent screens need it. Evict vehicle state on confirmed deletion and preserve refresh after an uncertain delete. Verify that editing `manufactureDate` or `mileageUnit` updates dependent views without rewriting schedules.

### 13. Take latest-service data out of the Schedule entity

Add a shared read result that carries the Schedule and its latest service separately. Keep the existing `last_service` wire relationship and ranking. Migrate the store and schedule card, then remove `Schedule.lastService` once all callers and fixtures have moved. Split the introduction and removal into separate review slices if needed. Represent unloaded history and loaded history with no match as separate states. Defer due-date policy. If due status is added later, derive it in the app from the vehicle, schedule, and latest-service result.

## Review log

### 2026-11-22 — Slice 1, awaiting review

- `TwApiClient.createVehicle` accepts an optional ID and sends it as `data.id` through the authenticated JSON:API client. Omitting it still lets the server generate the ID.
- The initial implementation required lowercase, hyphenated UUID v4 IDs and validated them before database access. Invalid IDs returned `400`, and the insert mapped only a `vehicles_pkey` unique violation to a generic `409`. The UUID validation follow-up below records the change to letter-case handling.
- Use-case tests exercise server-generated IDs, persistence of explicit IDs, malformed IDs, same-tenant and cross-tenant collisions, and concurrent inserts through independent connections. The cross-tenant test verifies that the other tenant still cannot fetch or list the vehicle.

Verification commands and results

- `make db-start` — PostgreSQL was healthy after running with Docker socket access.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart --reporter expanded` — baseline passed 17 tests. The new tests initially failed to compile without the client parameter. With the client change alone, the explicit ID persisted and the malformed ID, duplicate ID, and concurrent tests failed on `500` responses. With the server changes, all 21 passed.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 171 tests passed against PostgreSQL, including the final vehicle tests.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 3 shared tests passed. Shared analysis reproduced the baseline `unused_import` warning in `shared/lib/src/model/user.dart:1` and exited with an error.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format shared/lib/src/api/client/tw_api_client.dart server/lib/src/validation/uuid.dart server/lib/src/vehicles/vehicles_controller.dart server/lib/src/vehicles/vehicles_dao.dart server/test/usecases/vehicles_test.dart` — formatted the five changed Dart files. Running the same command with `--output=none --set-exit-if-changed` confirmed all five were formatted. `git diff --check` passed.

Slice 1 has no verification blockers. The repository-wide Makefile gate remains scheduled for final review. No running app was connected for hot reload. Next action is review of slice 1. Start slice 2 only after explicit approval.

### 2026-11-22 — Slice 1 review follow-up, awaiting review

Dropped the client-side requirement to construct a `NewResource` and send it with `RoutingClient.send`. Explicit IDs now use `RoutingClient.create`, which serializes a `Resource`. Omitted IDs use `createNew`. A create response without a vehicle now raises `InvalidResponse`.

- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 171 tests passed against PostgreSQL, including the 21 vehicle use-case tests.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 3 shared tests passed. Shared analysis exited with the same baseline `unused_import` warning in `shared/lib/src/model/user.dart:1`.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format shared/lib/src/api/client/tw_api_client.dart` and `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed shared/lib/src/api/client/tw_api_client.dart` — formatting passed. `git diff --check` passed.

No slice verification blockers. No running app was connected for hot reload. Slice 1 remains open for review and requires explicit approval before slice 2.

### 2026-11-22 — Slice 1 UUID validation follow-up, awaiting review

Dropped the lowercase-only input requirement. Validation uses `Uuid.isValidUUID` and requires the version digit to be `4`. Tests verify that uppercase input persists and returns a lowercase ID and that a case variant of an existing ID returns a generic `409` within and across tenants.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart --reporter expanded --plain-name 'persist an uppercase vehicle ID'` — the regression test reproduced the previous `400`.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart --reporter expanded` — all 22 tests passed against PostgreSQL after the validation change.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/validation/uuid.dart server/lib/src/vehicles/vehicles_controller.dart server/test/usecases/vehicles_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Slice 1 remains open for review and requires explicit approval before slice 2.

### 2026-11-22 — Slice 1 conflict handling follow-up, awaiting review

The vehicle DAO raises `DuplicateVehicleId` for a unique violation on `vehicles_pkey`. The controller catches that exception and returns `conflict()`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart --reporter expanded` — all 22 tests passed against PostgreSQL.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/vehicles/vehicles_controller.dart server/lib/src/vehicles/vehicles_dao.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 1.

### 2026-11-22 — Slice 1 exception naming follow-up, awaiting review

Moved the exception to `server/lib/src/db/duplicate_id.dart` and renamed it `DuplicateId`. Vehicle creation still maps a `vehicles_pkey` violation to `409`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart --reporter expanded` — all 22 tests passed against PostgreSQL.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/db/duplicate_id.dart server/lib/src/vehicles/{vehicles_controller,vehicles_dao}.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 1.

### 2026-11-22 — Slice 1 approved

The user approved slice 1 and authorized work on slice 2.

### 2026-11-22 — Slice 2, awaiting review

Slice 1 was committed as `3ba1435` (`Support client-generated vehicle IDs`) before work on slice 2. Schedule creation now uses `RoutingClient.create` for explicit IDs and `createNew` for server-assigned IDs. The server validates new IDs with the existing v4 check and parent IDs by UUID format so existing IDs can use any version. The insert returns the stored IDs, including PostgreSQL's lowercase representation. The controller returns `400` for malformed IDs, preserves `404` for missing or foreign parents, and maps only a `schedules_pkey` violation to a generic `409`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/schedules_test.dart --reporter expanded` — baseline passed 31 tests. The added tests initially failed to compile without the client parameter. All 35 passed after the client and server changes.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/schedules_test.dart --reporter expanded --name 'persist an explicit schedule ID|reject malformed and non-v4|validate schedule parent UUID|duplicate schedule IDs'` — all four regression tests failed with the client change alone. The response echoed uppercase IDs, and malformed or duplicate inputs returned `500`.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 176 tests passed against PostgreSQL.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 3 shared tests passed. Shared analysis reproduced the existing `unused_import` warning at `shared/lib/src/model/user.dart:1`.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed shared/lib/src/api/client/tw_api_client.dart server/lib/src/schedules/schedules_controller.dart server/lib/src/schedules/schedules_dao.dart server/test/usecases/schedules_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 2. Start slice 3 only after explicit approval.

### 2026-11-22 — Slice 2 uniqueness handling follow-up, awaiting review

The schedule and vehicle DAOs now map `UniqueViolationException` to `DuplicateId` based on the target table alone. Both controllers return the same generic `409`. The slice 1 brief records this rule for later create slices.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/vehicles_test.dart test/usecases/schedules_test.dart --reporter expanded` — all 57 tests passed against PostgreSQL.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/vehicles/vehicles_dao.dart server/lib/src/schedules/schedules_dao.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 2.

### 2026-11-22 — Slice 2 relationship validation follow-up, awaiting review

Schedule creation now uses `isUuidV4` for both explicit schedule IDs and vehicle relationship IDs. Malformed or non-v4 relationship IDs return `400`. Valid v4 IDs for missing or foreign parents still return `404`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/schedules_test.dart --reporter expanded --plain-name 'reject malformed and non-v4 vehicle relationship IDs'` — the regression test reproduced the previous `404` for a v7 parent ID.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/schedules_test.dart --reporter expanded` — all 35 tests passed against PostgreSQL after the validation change.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/schedules/schedules_controller.dart server/test/usecases/schedules_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 2.

### 2026-11-22 — Slice 2 approved

The user approved slice 2 and authorized work on slice 3.

### 2026-11-22 — Slice 3, awaiting review

Slice 2 was committed as `4881b71` (`Support client-generated schedule IDs`) before work on slice 3. Service creation now uses `RoutingClient.create` for explicit IDs and `createNew` for server-assigned IDs. The server validates explicit service IDs and vehicle relationship IDs as hyphenated UUID v4 before PostgreSQL casts, accepts mixed case, and returns the stored lowercase IDs. The service insert maps a uniqueness violation on the services table to `DuplicateId` and the controller returns a generic `409`. Valid v4 IDs for missing or foreign parents still return `404`. Date and odometer validation still runs in the existing transaction.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/services_test.dart --reporter expanded` — the baseline passed 36 tests. The added tests initially failed to compile without the client parameter. All 40 passed after the client and server changes.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/services_test.dart --reporter expanded --name 'persist an explicit service ID|reject malformed and non-v4 service|explicit IDs preserve service|duplicate service IDs'` — with the client change alone, the uppercase ID and domain validation tests passed. The malformed ID and duplicate ID tests failed on `500` responses.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 180 tests passed against PostgreSQL.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 3 shared tests passed. Shared analysis exited with the existing `unused_import` warning at `shared/lib/src/model/user.dart:1`.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed shared/lib/src/api/client/tw_api_client.dart server/lib/src/services/services_controller.dart server/lib/src/services/services_dao.dart server/test/usecases/services_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 3. Start slice 4 only after explicit approval.

### 2026-11-22 — Slice 3 uniqueness handling follow-up, awaiting review

The service DAO maps any `UniqueViolationException` from the insert to `DuplicateId`. The controller returns a generic `409`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/services_test.dart --reporter expanded` — all 40 tests passed against PostgreSQL.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/services/services_dao.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 3.

### 2026-11-22 — Slice 3 approved

The user approved slice 3 and authorized work on slice 4.

### 2026-11-22 — Slice 4, awaiting review

Slice 3 was committed as `a6cd4d1` (`Support client-generated service IDs`) before work on slice 4. Free-form and schedule-linked operations accept optional explicit UUID v4 IDs. The server uses the same validation for service and schedule relationship IDs and returns the stored lowercase IDs. A repeated operation ID returns a generic `409` when the request passes the other create checks. A different operation ID for an existing service and schedule link still returns `400`. The end-to-end test creates and lists a vehicle, schedule, service, and both operation types using explicit IDs. Session creation continues to use `createNew`.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/operations_test.dart --reporter expanded` — the baseline passed 48 tests. The new tests initially failed to compile without the client parameter. All 51 passed after the client and server changes.
- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/usecases/operations_test.dart --reporter expanded --name 'complete flow with explicit IDs|reject malformed and non-v4 operation|duplicate operation IDs'` — with the client change alone, the explicit-ID flow passed, malformed IDs returned `500`, and repeating a linked operation ID returned `400`.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 183 tests passed against PostgreSQL.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 3 shared tests passed. Shared analysis exited with the existing `unused_import` warning at `shared/lib/src/model/user.dart:1`.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed shared/lib/src/api/client/tw_api_client.dart server/lib/src/services/operations_controller.dart server/lib/src/services/operations_dao.dart server/test/usecases/operations_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Next action is review of slice 4. Start slice 5 only after explicit approval.

### 2026-11-22 — Slice 4 approved

The user approved slice 4 and authorized work on slice 5.

### 2026-11-22 — Slice 5, awaiting review

Slice 4 was committed as `b247e7a` (`Support client-generated operation IDs`) before work on slice 5. The vehicle form allocates one UUID v4 on the first valid create submission and uses it on retries. Edits keep the existing ID. The backend adapter passes the draft ID to the API and translates HTTP `409` to a vehicle creation conflict. The form keeps its inputs and stays open on conflict, tells the user to check the garage, and asks the garage to reload using its existing list model. The successful save still returns to the garage.

- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/garage test/ui/form/form_submission_controller_test.dart --reporter expanded` — all 38 baseline tests passed. The new regression tests initially failed to compile without draft ID tracking in the vehicle repo stub.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter pub get --offline` — resolved the existing UUID 4.6.0 package as a direct dependency.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 214 app tests passed. The vehicle tests cover UUID reuse, the submission guard, edits, the lost-response and conflict flow, and adapter handling of HTTP `409` and `503`.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed app/lib/app/vehicle_repo.dart app/lib/data/backend_vehicle_repo.dart app/lib/testing/stub.dart app/lib/ui/garage/{vehicle_form_screen,garage_screen}.dart app/test/data/backend_vehicle_repo_test.dart app/test/ui/garage/{vehicle_form_screen_test,garage_screen_test}.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Production API compatibility was not verified. Release the app after the compatible vehicle create API is available. Next action is review of slice 5. Start slice 6 only after explicit approval.

### 2026-11-22 — Slice 5 approved

The user approved slice 5 and requested a commit. Slice 6 is pending further instructions.

### 2026-11-22 — Shared resource ID follow-up

Extracted UUID v4 generation and validation into `ResourceId` in `shared/lib/resource_id.dart`. The vehicle form uses it for draft IDs. The four server create controllers use it for server-assigned IDs and for validating explicit IDs and relationships. The app now gets UUID support through the shared package. Slice 6 remains pending.

- From `shared`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test test/resource_id_test.dart --reporter expanded` — the new tests initially failed to compile before the shared class was added.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter pub get --offline` — resolved UUID 4.6.0 through the shared package.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 214 app tests passed.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 183 server tests passed against PostgreSQL.
- `make -k DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app analyze-shared analyze-server test-shared` — app and server analysis passed and all 6 shared tests passed. Shared analysis still reports the existing unused import in `shared/lib/src/model/user.dart:1`.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed shared/lib/resource_id.dart shared/test/resource_id_test.dart app/lib/ui/garage/vehicle_form_screen.dart app/test/ui/garage/vehicle_form_screen_test.dart server/lib/src/schedules/schedules_controller.dart server/lib/src/services/{operations,services}_controller.dart server/lib/src/vehicles/vehicles_controller.dart` and `git diff --check` — passed.

No verification blockers. No running app was connected for hot reload. Next action is review of the extraction.

### 2026-11-22 — Server UUID dependency follow-up

Migrated server user and session IDs, login nonces, request log IDs, and test fixtures to `ResourceId`. Tests use a fixed v7 fixture to exercise v4 rejection. Removed the server's direct UUID dependency, leaving the shared package as its owner.

- From `server`, `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart pub get --offline` — UUID 4.6.0 resolved transitively through the shared package.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart test-server` — all 183 tests passed against PostgreSQL.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-server` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed server/lib/src/auth/sessions_dao.dart server/lib/src/server/server.dart server/lib/src/users/users_dao.dart server/test/usecases/{harness,operations_test,schedules_test,services_test,sessions_test,vehicles_test}.dart` and `git diff --check` — passed.

No verification blockers. No running app was connected for hot reload. Slice 6 remains pending while the extraction is reviewed.

### 2026-11-22 — Slice 6, awaiting review

The shared ID refactor was committed as `9a1fdc0` (`Share UUID generation and validation across app and server`) before work on slice 6. The schedule form allocates a UUID v4 with `ResourceId` on the first valid create submission and reuses it on retry. Edits retain the existing ID. The backend adapter sends the draft ID with the vehicle relationship and maps HTTP `409` to a schedule creation conflict. The form stays open, retains its inputs, and asks the owning schedule list to refresh on conflict. Successful saves still return to the list.

- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/schedules test/ui/form/form_submission_controller_test.dart --reporter expanded` — all 43 baseline tests passed.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/schedules --reporter expanded` — the new regressions initially failed to compile without draft ID tracking in the schedule repo stub.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 217 app tests passed. Schedule coverage includes the submission guard, UUID reuse, edit identity, the lost-response conflict and refresh flow, and the adapter's request payload and HTTP `409` and `503` handling.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed app/lib/app/schedule_repo.dart app/lib/data/backend_schedule_repo.dart app/lib/testing/stub.dart app/lib/ui/schedules/{schedule_form_screen,schedule_screen}.dart app/test/data/backend_schedule_repo_test.dart app/test/ui/schedules/{schedule_form_screen_test,schedule_screen_test}.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Production API compatibility remains unverified. Release the app after the compatible schedule create API is available. Next action is review of slice 6. Start slice 7 only after explicit approval.

### 2026-11-22 — Slice 6 shared create conflict follow-up, awaiting review

Replaced the vehicle and schedule creation exceptions with the app-level `CreateConflict`. Both backend adapters map HTTP `409` to it. Each form retains its existing message and refreshes its own list.

- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 217 tests passed, including both adapter mappings and both lost-response widget flows.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed app/lib/app/{create_conflict,vehicle_repo,schedule_repo}.dart app/lib/data/backend_{vehicle,schedule}_repo.dart app/lib/testing/stub.dart app/lib/ui/garage/vehicle_form_screen.dart app/lib/ui/schedules/schedule_form_screen.dart app/test/data/backend_{vehicle,schedule}_repo_test.dart` and `git diff --check` — passed.

No verification blockers. No running app was connected for hot reload. Next action is review of slice 6.

### 2026-11-22 — Slice 6 approved

The user approved slice 6 and authorized work on slice 7.

### 2026-11-22 — Slice 7, awaiting review

Slice 6 was committed as `1d176c0` (`Generate schedule IDs in the app form`) before work on slice 7. The service form assigns a UUID v4 on the first valid create submission and reuses it on retry. Editing preserves the existing ID. The backend adapter passes the draft ID with the vehicle relationship and maps HTTP `409` to the shared `CreateConflict`.

A conflict keeps the form and its inputs open. When the form is opened from service history, the list reloads immediately. The Garage shortcut has no service list open, so its conflict message offers **View history**, which opens and loads the selected vehicle's history. Back returns to the draft. Successful saves from the Garage shortcut still open operations.

- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/services test/ui/garage/garage_screen_test.dart test/ui/form/form_submission_controller_test.dart --reporter expanded` — all 77 baseline tests passed.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/services test/ui/garage/garage_screen_test.dart --reporter expanded` — the new tests initially failed to compile without draft ID tracking in the service repo stub.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 221 app tests passed, including draft ID reuse, edit identity, both service conflict flows, preserved success navigation, and adapter handling of HTTP `409` and `503`.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed app/lib/app/service_repo.dart app/lib/data/backend_service_repo.dart app/lib/testing/stub.dart app/lib/ui/services/{service_form_screen,service_screen}.dart app/lib/ui/garage/garage_screen.dart app/test/data/backend_service_repo_test.dart app/test/ui/services/{service_form_screen_test,service_screen_test}.dart app/test/ui/garage/garage_screen_test.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Production API compatibility remains unverified. Release the app after the compatible service create API is available. Next action is review of slice 7. Start slice 8 only after explicit approval.

### 2026-11-22 — Slice 7 approved

The user approved slice 7 and authorized work on slice 8.

### 2026-11-22 — Slice 8, awaiting review

Slice 7 was committed as `9aab7b7` (`Generate service IDs in the app form`) before work on slice 8. The operation form assigns one UUID v4 on the first valid create submission and uses it for free-form and schedule-linked work, including when the user changes creation paths after a failure. Edits retain the existing ID. Both backend create paths send the ID and map HTTP `409` to the shared `CreateConflict`.

A conflict keeps the draft open, shows a message, refreshes the selected service's operations, and notifies the parent service history through the existing callback. The submission guard and successful save navigation are preserved.

- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/operations test/ui/form/form_submission_controller_test.dart --reporter expanded` — all 67 baseline tests passed.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub test/ui/operations --reporter expanded` — the new tests initially failed to compile without draft ID tracking in the operation repo stub.
- From `app`, `/Users/f3ath/bin/flutter/bin/flutter test --no-pub --reporter expanded` — all 227 app tests passed, including retry identity, switching creation paths, edit identity, the linked-operation conflict and refresh flow, and both adapter paths for HTTP `409` and `503`.
- `make DART=/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart analyze-app` — no issues found.
- `/Users/f3ath/bin/flutter/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed app/lib/app/operation_repo.dart app/lib/data/backend_operation_repo.dart app/lib/testing/stub.dart app/lib/ui/operations/{operation_form_screen,operation_screen}.dart app/test/data/backend_operation_repo_test.dart app/test/ui/operations/{operation_form_screen_test,operation_screen_test}.dart` and `git diff --check` — passed.

No slice verification blockers. No running app was connected for hot reload. Production API compatibility remains unverified. Release the app after the compatible operation create API is available. Next action is review of slice 8. Start slice 9 only after explicit approval.

### 2026-11-22 — Slice 8 approved

The user approved slice 8 and requested a commit. Slice 9 is pending approval to begin.
