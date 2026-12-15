# Study Hub changelog

This changelog groups the full Git history into user-facing releases. Related code, styling, documentation, and cache commits are grouped together instead of listing every internal commit separately.

## Versioning

- Feature releases increment the middle number: `0.2.0`, `0.3.0`, and so on.
- Smaller fixes and polish updates increment the last number: `0.2.1`, `0.3.1`, and so on.
- All releases before 1.0.0 are beta releases.

## 0.6.3 beta — December 14, 2026
<small>2 commits</small>
- Fixed the connection between the administrator cosmetics editor and the student XP shop so active shop items can appear for students.
- Added Hide/Show controls for shop items in Admin Studio.
- Added permanent item deletion, including cleanup of student inventories and equipped cosmetics.
- Prevented deleting a cosmetic while a Battle Pass tier still uses it. The tier reference must be removed first.
- Added the Supabase migration needed for the updated shop response and delete action.

## 0.6.2 beta — December 14, 2026
<small>12 commits</small>
- Made multiple-choice the default quiz format. True/False mixing is now optional and off by default.
- Removed duplicate answer choices before quizzes begin, while keeping differently capitalized choices distinct.
- Added checks for questions that do not have enough unique choices or are missing a valid correct answer.
- Corrected the lynx food-chain question so only one answer choice ends with the lynx.
- Allowed server-graded quizzes to work without exposing answer keys in the client.
- Updated release notes, documentation, and cached assets for the quiz changes.

## 0.6.1 beta — December 11, 2026
<small>8 commits</small>
- Reworded answer choices in 19 flagged practice questions so the correct answer is not automatically the longest.
- Added an administrator tool to apply the answer-choice improvements to the Supabase question bank.
- Added interactive question previews so administrators can test how questions appear before using them.
- Improved the preview styling and documented the question review tools.

## 0.6.0 beta — December 11, 2026
<small>8 commits</small>
- Added administrator controls to hide unfinished student-facing sections.
- Added an announcement editor for administrators.
- Added dismissible announcements for students.
- Added startup error alerts and improved the display of site controls and announcements.

## 0.5.2 beta — December 11, 2026
<small>3 commits</small>
- Improved the wording used in 1v1 battles.
- Improved language detection for True/False questions.
- Fixed the language helper used when converting questions to True/False.
- Used the source question bank for the True/False conversion so the conversion can be handled more securely.

## 0.5.1 beta — December 11, 2026
<small>7 commits</small>
- Added optional True/False questions to Math and Science quizzes.
- Updated 1v1 battles to use multiple-choice answers when question options are available.
- Improved the appearance of multiple-choice answers in battles.
- Updated release notes, documentation, and cached assets for the quiz changes.

## 0.5.0 beta — December 11, 2026
<small>7 commits</small>
- Added a built-in calculator with clickable keys and keyboard/numpad support.
- Added current rank progress and the XP needed to reach the next rank.
- Added release notes, issue reporting, administrator alert buttons, and a profile close button.
- Added the source for a secure Telegram alert integration endpoint. Telegram delivery still requires deployment and private secrets.
- Improved calculator and rank panel styling and added render/question-report events for the new tools.

## 0.4.1 beta — December 11, 2026
<small>2 commits</small>
- Fixed calculator keyboard input so it is handled before quiz keyboard shortcuts.
- Reset calculator state between questions.

## 0.4.0 beta — December 11, 2026
<small>8 commits</small>
- Added an IXL-inspired Math 9 Scale Factors practice module.
- Added hints, worked steps, practice levels, and streaks.
- Added graph-based triangle exercises and an optional calculator.
- Improved triangle diagrams and navigation in the Math practice area.

## 0.3.1 beta — December 11, 2026
<small>6 commits</small>
- Fixed fallback rendering when a social profile is missing a profile picture.
- Fixed duplicate declarations affecting the leaderboard and battle pages.
- Refreshed the app and service-worker caches after the fixes.

## 0.3.0 beta — December 10–11, 2026
<small>10 commits</small>
- Added social profiles and a friends interface.
- Added cosmetic sharing and social notifications.
- Made both players' profiles clickable in 1v1 battles.
- Displayed equipped profile cosmetics on player profiles.
- Improved the styling and rendering of social profiles and the friends interface.

## 0.2.1 beta — December 9, 2026
<small>6 commits</small>
- Fixed a startup crash caused by a reassigned navigation constant.
- Fixed an administrator navigation startup error.
- Improved startup error messages and directed administrator-related errors to the administrator.
- Fixed an ambiguous `item_type` reference in the cosmetics SQL function.
- Added clearer administrator guidance when the rewards service reports an error.

## 0.2.0 beta — December 9, 2026
<small>19 commits</small>
- Added the XP shop, profile rewards, cosmetics inventory, challenge rewards, and live quiz score counters.
- Added Admin Studio with an editable shop, custom pages, and Battle Pass administration.
- Added a first-login tutorial and a collapsible sidebar.
- Added custom profile frames and nameplates, including support for equipped artwork.
- Added rank emblems for Unranked, Bronze, Silver, Gold, Platinum, and Diamond.
- Added missing navigation and reward icons.
- Documented the required artwork filenames and image dimensions.

## 0.1.1 beta — December 3, 2026
<small>2 commits</small>
- Refactored the main action handler for quiz and administrator actions.
- Added the MIT License.

## 0.1.0 beta — December 3, 2026
<small>4 commits</small>
- Created the initial Study Hub repository and published the V4 release.
- Added an image bank for guest users.
- Recorded the subsequent V5 milestone in the repository history.

## Release history coverage
All 104 commits in the repository history through December 14, 2026 are represented above. Feature work, fixes, styling, documentation, release-note updates, and cache refreshes are grouped under the release they supported.

## Planned release
- Study Hub 1.0.0 target: September 1, 2027 (tentative).
