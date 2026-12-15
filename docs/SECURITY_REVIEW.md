# Study Hub Security Review

Reviewed: 2026-12-15
Scope: connected production schema, policies, SECURITY DEFINER functions, and current frontend access patterns. Read-only review only.

## High-priority findings

### 1. Unit metadata is publicly readable
The live `public.units` table has a SELECT policy named `read_units` with role `public` and predicate `true`. The student app obtains its unit list through the authenticated `hub('dashboard')` RPC, which filters by `private.hub_access`. The inspected frontend does not directly query `/rest/v1/units`. This makes the public policy broader than the app's current class-scoped access pattern.

**Planned fix:** verify guest-mode and external integrations, then replace broad read access with a class-membership/admin predicate. Do not apply until the exact policy and guest requirements have been regression-tested.

### 2. SECURITY DEFINER functions callable by anonymous users
The live database exposes these SECURITY DEFINER functions to the `anon` role:
- `public.hub_site_controls()`
- `public.is_admin()`
- `public.register_profile()` (trigger function)

The first returns public feature flags and announcement content, which appears intentional. `is_admin()` returns only whether the current caller's profile is admin and should not need anonymous execution. `register_profile()` is a trigger function and should not be directly callable through the API.

**Planned fix:** revoke direct API execution for `is_admin()` and `register_profile()` from PUBLIC/anon while preserving trigger operation. Keep public site controls only if the intended public announcement/feature response is confirmed. Verify function grants after migration.

### 3. Role model is currently admin/student only
The `profiles` table uses a boolean `admin` flag. The main `hub` RPC uses that flag for owner/admin privileges, and `private.hub_access` grants access to all classes for admins or members of a non-archived class. There is no teacher assignment model.

**Planned fix:** introduce an additive role/assignment model, retaining `profiles.admin` as a compatibility owner flag until all authorization paths are migrated and tested. Teacher authority must be checked server-side and scoped to assigned classes. New profiles must remain students by default. Only an existing owner can grant teacher or owner privileges.

### 4. RLS is enabled without direct policies on many tables
Many private and application tables intentionally have RLS enabled with no direct policies; data is accessed through SECURITY DEFINER RPCs. Do not add broad policies just to silence advisor warnings. Audit each RPC's caller identity, row ownership, class scope, and role check.

### 5. Function execute grants require careful treatment
The main `public.hub(text,jsonb)` RPC is SECURITY DEFINER with an empty search_path and execute granted to authenticated users. It checks for a profile and uses `private.hub_access` for class-scoped student operations; administrative branches are gated by the existing admin flag. Other administrative RPCs inspected also check the caller's admin profile. The trigger function and public helper grants need cleanup as described above.

## Existing safeguards observed

- SECURITY DEFINER functions reviewed use an empty search_path.
- `private.hub_access` permits access only to an admin or a member of the specified, non-archived class.
- The `hub('dashboard')` RPC filters classes and units by `hub_access`.
- Quiz start and notes access check class access server-side.
- Battle challenge creation checks both participants' class access.
- Admin account operations check the caller's admin flag and protect admin accounts from deletion.
- The frontend does not directly select from `public.units`; it calls RPCs for dashboard data.

## Performance follow-up

Supabase advisors report unindexed foreign keys and RLS init-plan warnings. These should be addressed in a separate additive migration after confirming existing indexes and query plans. Avoid duplicate indexes and unnecessary production load.

## Test requirements before applying database changes

1. Anonymous caller cannot read class unit metadata directly.
2. Student A cannot read Student B's private attempts or class-only content.
3. Student in Class A cannot access Class B via RPC parameters or REST.
4. Teacher can manage only explicitly assigned classes.
5. Teacher cannot grant themselves teacher/owner privileges or manage unassigned classes.
6. Existing owner retains all current owner/admin abilities.
7. New account registration always creates a student profile.
8. Public site announcement/features remain available only as intended.
9. Existing accounts, class memberships, quiz attempts, XP, earned-question history, battle records, cosmetics, and rewards remain unchanged.
10. Existing student workflows continue to work after policy and RPC changes.

## Change status

No production database changes were made during this review. All remediation is planned for additive migration files and a review branch first.
