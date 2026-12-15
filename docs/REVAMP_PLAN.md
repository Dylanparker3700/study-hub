# Study Hub Revamp Plan

## Safety rules

- Preserve every existing account, profile, class, membership, question, attempt, XP balance, achievement, inventory item, friendship, and saved record.
- Use additive, backwards-compatible database changes.
- Do not reset the project or drop tables, columns, policies, functions, or storage objects as part of the revamp.
- Keep production changes separate from code review. Test changes before deployment.
- Never rely on frontend-only role checks for authorization.

## Confirmed production baseline (2026-12-15)

The connected Supabase project is healthy. The live database currently contains 22 profiles, 2 classes, 32 class memberships, 245 questions, 145 quiz attempts, more than 1,300 earned-question records, cosmetic inventory/equipped items, challenge claims, battle matches, and question reports. Counts are point-in-time snapshots and can change as students use the app.

The application is a vanilla JavaScript SPA served through GitHub Pages. It has no conventional build pipeline. The existing navigation is client-side page state rather than URL-based routing. Authentication sessions are currently stored in sessionStorage, so they do not reliably survive a browser restart.

## Security observations

1. The main `public.hub(text,jsonb)` RPC is SECURITY DEFINER, pins an empty search_path, requires an authenticated profile, and checks class membership for student quiz, notes, and battle operations. Administrative actions are gated by the profile's admin flag.
2. RLS is enabled on the inspected public tables. The current public read policy on `public.units` is `USING (true)`, which makes unit metadata readable without the class membership checks used by the RPC. Review and replace this only after confirming every current frontend and guest-mode dependency.
3. The current data model has a boolean admin flag, not teacher-scoped roles. Teacher dashboards cannot be safely introduced by adding frontend conditionals alone.
4. Some SECURITY DEFINER functions have execute privileges only for the database owner; the main hub RPC is granted to authenticated users. Review each callable function and its grants before changing any privileges.
5. Supabase security advisories previously reported publicly executable SECURITY DEFINER functions and disabled leaked-password protection. Recheck the current advisories and verify intended function exposure before remediation.

## Planned delivery sequence

### Phase 1 — foundation
- Persist sessions across browser restarts, migrating existing sessionStorage sessions without forcing existing users to sign in again.
- Establish a testable branch and reviewable pull requests.

### Phase 2 — authorization and data model
- Define owner, teacher, and student capabilities.
- Add teacher assignments and class-scoped authorization using additive schema changes.
- Keep the existing admin flag as a compatibility bridge until the new owner role is verified.
- Review RPC grants, RLS policies, profile registration, class-code handling, and public site settings.
- Add regression checks for cross-class reads and unauthorized role escalation.

### Phase 3 — navigation and dashboards
- Add URL-based routes for the home, login, student, teacher, owner, and help areas.
- Build role-appropriate dashboards while reusing the existing learning, quiz, flashcard, progress, leaderboard, and rewards systems.
- Preserve the current page features until replacement screens are verified.

### Phase 4 — quality and rollout
- Improve responsive layouts, accessibility, empty/loading/error states, and navigation consistency.
- Test on desktop, tablet, and mobile.
- Verify account persistence, class boundaries, XP/history preservation, and existing student workflows.
- Deploy only after review and smoke tests.

## Current change

The draft foundation PR changes only authentication persistence in `app.js`. It writes sessions to localStorage, migrates a legacy sessionStorage value at startup, and clears both copies on sign-out. No database changes or production data changes were made. Browser-level testing and deployment are still pending.


## Progress update (2026-12-15)

- Session persistence change is on this branch. It migrates the previous sessionStorage value to localStorage and clears both on sign-out. It has not yet been browser-tested.
- GitHub Pages now has a `404.html` fallback and the document base URL is set to the site root so assets can load when a nested URL is opened directly.
- Initial browser-history routing is in place for `/student`, `/admin`, `/login`, and `/help`. The `/teacher` path currently falls back to the student area because no teacher role or class assignment authorization exists yet. It is deliberately not presented as a working teacher dashboard.
- The branch is 6 commits ahead of `main`, with no changes on top of the base branch. The draft PR remains unmerged.

## Current security-advisor snapshot

The latest Supabase security advisor still reports three anonymous-callable SECURITY DEFINER functions (`hub_site_controls`, `is_admin`, and `register_profile`), thirteen authenticated-callable SECURITY DEFINER functions, and leaked-password protection disabled. These are review items, not proof that each function is exploitable: the main RPC and several helper functions perform authorization checks internally. The private schema and several intentionally RPC-only tables have RLS enabled without direct policies; do not add broad policies merely to silence the linter. Before changing grants, inspect each function body, trigger dependencies, and frontend calls. No production database changes have been made.


## Implementation progress (2026-12-16)

The branch now includes the initial owner and teacher workspace UI, owner-only teacher grant/revoke and class assignment controls, teacher class creation, roster enrollment by username, test/assignment creation, and four-choice question authoring. The new SQL migration is additive and has not been applied to the connected production project. Existing student learning features remain in place. See `docs/REVAMP_IMPLEMENTATION.md` for exact scope and verification requirements.

The current patch is a foundation, not the finished full revamp. Assignment submissions/grading, true/false and written quiz question types, complete teacher editing/deletion workflows, automated browser testing, and the production security remediation are still outstanding. Do not merge or deploy until the migration is tested in a non-production environment and the role-boundary regression checks pass.
