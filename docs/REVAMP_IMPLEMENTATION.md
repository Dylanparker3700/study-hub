# Study Hub revamp implementation

This document tracks the implementation on `autopilot/revamp-foundation`. It is not a claim that production has been upgraded.

## Visual direction

- Dark charcoal base: `#1C1C1C`
- Elevated cards: `#282828`
- Primary blue: `#2949DB`
- Pink selected/secondary accent: `#EE8BB5`
- Purple accent: `#7775DD`
- Rounded cards, restrained gradients on hero/class headers, compact readable type, and responsive layouts.
- Keep the existing light theme and accessible focus states.
- Preserve the existing student learning experience rather than replacing working quiz, flashcard, XP, rank, battle, and rewards flows.

## Role model

- Student is the default for new accounts.
- Owner remains the existing `profiles.admin = true` capability for compatibility.
- Teacher is an explicit owner-granted role in `private.hub_teacher_roles`.
- Teacher class access is explicit in `private.hub_teacher_classes`.
- Students cannot grant teacher access, assign themselves classes, or create classes through the teacher RPC.
- Owner can grant/revoke teacher access and assign/unassign classes.
- Teacher RPCs check the authenticated user and assigned class on the server. Frontend role checks are only navigation and presentation.

## Implemented in this branch

1. Persistent auth session storage with migration from legacy sessionStorage.
2. GitHub Pages `404.html` route fallback and root-relative asset base.
3. Initial route support for student, login, help, admin/owner, and teacher workspaces.
4. Owner workspace with class/student/teacher overview and grant, revoke, and class assignment controls.
5. Teacher workspace with assigned classes, class creation, roster view, enrollment by username, test/assignment creation, and four-choice question authoring with optional translation and image URL.
6. Additive SQL migration defining teacher roles, teacher-class assignments, owner role management, teacher management RPCs, and class-scoped access checks.
7. Updated charcoal/blue/pink/purple visual tokens.
8. Loaded role metadata during authenticated refresh so teacher navigation is available without forcing teachers out of the student dashboard.
9. Kept teacher/owner routes synchronized with browser history and added owner controls to unassign an individual class without revoking the teacher's entire role.

## Migration behavior

The SQL migration creates new private tables and new RPCs. It does not drop or truncate existing tables, accounts, classes, questions, quiz attempts, XP, earned-question history, cosmetics, battles, or memberships. It preserves the existing owner boolean as a compatibility bridge.

The migration has **not** been applied to Supabase. Until it is applied, the new teacher and owner role screens cannot load their role data. Do not deploy the frontend independently of the reviewed database migration.

## Not complete yet

- The teacher builder currently supports the existing four-choice question format. True/false and written-response quiz types require a coordinated change to the quiz session RPC and question rendering/answer validation.
- Assignment submission, teacher grading/feedback, scheduled release windows, and richer class analytics are not yet implemented.
- Question editing/deletion UI for teachers is not yet complete; server-side question creation is scoped to assigned classes.
- OAuth providers (Google/Apple), password protection settings, and full account recovery polish are not part of this patch.
- Production security cleanup (including the broad `units` read policy and function grants) remains a separate reviewed migration. Existing RPC-only private tables intentionally have no direct client policies.
- Automated browser tests and desktop/tablet/mobile smoke tests remain required.
- The role UI changes still need runtime verification against a non-production Supabase environment; the migration remains unapplied.

## Required verification before merge/deploy

1. Apply the migration to a non-production Supabase branch/project first.
2. Test owner grant/revoke and class assignment, including attempts by a student to call the owner RPC.
3. Test a teacher against an assigned class and a different unassigned class, both through the UI and direct RPC calls.
4. Test class creation, enrollment, test creation, and question creation with valid and invalid input.
5. Test existing student signup, login persistence, quizzes, flashcards, history, XP, leaderboards, battles, rewards, and account settings.
6. Open `/student`, `/teacher`, `/owner`, `/login`, and `/help` directly and test browser back/forward.
7. Test responsive layouts at phone, tablet, and desktop widths.
8. Re-run Supabase security advisors and verify no unintended public access was introduced.
9. Only after successful review and smoke tests, merge and deploy.


## Full visual redesign (2026-12-16)

The earlier incremental dashboard styling was not considered a finished visual direction. A full application-wide visual system has now been added to the stylesheet and asset versions refreshed. It applies consistently to the student dashboard, class and test views, quizzes, results, progress, leaderboard, rewards, flashcards, admin tools, teacher and owner workspaces, forms, tables, dialogs, and mobile navigation.

Design direction: restrained charcoal surfaces, clearer hierarchy, consistent spacing, one strong blue action color, limited secondary pink/purple accents, subtle borders, calmer cards, accessible focus states, and responsive layouts. The intent is to replace the mixed gradients, inconsistent card treatments, and overly busy visual elements from the old UI rather than merely recolor the home screen.

The visual changes are isolated to the revamp branch. A static CI run is in progress; no browser-based visual regression or device testing has yet been completed. The production site and database remain unchanged.
