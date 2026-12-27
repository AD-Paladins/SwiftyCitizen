# F1 advisor follow-ups (iOS)

Header: the two follow-ups recorded from the PR #48 judgment day: the 65/20 picker row has
no hint toward the eligibility toggle when saving fails validation, and the mismatch copy
still names the filing date instead of the recommended version (Web parity, PR #16 fix).

## Specs
- S1: selecting 65/20 in the picker without the eligibility toggle shows a hint pointing
  to the toggle alongside the mismatch warning (en + es-419).
- S2: the mismatch warning copy names the recommended version, matching Web copy:
  "The selected version (…) doesn't match the version recommended for your filing date and
  eligibility (…)." (en + es-419).

## Tasks
- T1 (S1): conditional hint key + view wiring.
- T2 (S2): mismatch copy sync in Localizable.xcstrings (en + es-419).
- T3: verification (VersionAdvisorTests + config view compile; xcstrings JSON valid).

## Log
L1 (user, verbatim): "Dale, haz los merges como admin. Luego crea branch o branches por el/los follow ups"
L2 (evidence, 2026-12-27): T1-T2 implemented (configSixtyFiveTwentyHint key en+es-419 and
conditional warning above SaveSection; mismatch suffix synced to the Web copy).
Verification: Localizable.xcstrings JSON valid; VersionAdvisorTests 11/11 TEST SUCCEEDED
(app target compiles with the new view code).

## Judgment day (PR #50, 2026-12-27, parent-judged inline)

Ledger (self-judged, frozen at PR head): JD-P-001 SUGGESTION — configSixtyFiveTwentyHint
was inserted after the configVersionMismatch* blocks, breaking the file's alphabetical key
order (Xcode would reorder on next save and churn the diff); fixed by moving the block
before configVersionMismatchEnd. No severe rows: the hint condition, both locales of the
synced mismatch copy and the view wiring verified against the diff. Verification:
Localizable.xcstrings JSON valid after the move.
