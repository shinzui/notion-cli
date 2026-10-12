--| Shared bug-report profile. Bump the tag and semantic hash together.
--
-- A bug report here is a broken provision claim: behavior ntn already says it
-- has, which observably does not hold. Behavior ntn never provided belongs in
-- ../docs/improvement-requests/ instead.
--
-- Loading v0.15.0 requires okf 0.9.0.0 or later.
let Profiles =
      https://raw.githubusercontent.com/shinzui/okf-profiles/v0.15.0/package.dhall
        sha256:e1e7eaac9d08fd3409fe0d19057dba5634a4186733ccbf28323e9aa2a2512dc0

in  Profiles.coordination.bugReports
