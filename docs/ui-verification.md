# UI verification workflow

`.github/workflows/ui.yml` runs on a macOS simulator in GitHub
Actions (public repo, standard runners are free):

- Trigger: manual only (`workflow_dispatch`). It is the
  pre-release gate, not a per-push or per-tag job.
- Runs unit tests + XCUITest (`UITests/ScreenshotTests.swift`):
  four tabs, seeded update red dot, seeded backup list with
  thumbnails and delete buttons, delete-row flow, fresh-install
  empty states. Key elements are asserted, so logic regressions
  fail the run.
- Each case attaches a named screenshot; the workflow exports them
  from the `.xcresult` bundle into the `ui-screenshots` artifact
  (log + result bundle in `ui-test-results`).

## Fix loop

1. Trigger the workflow (Actions tab, or `gh workflow run ui.yml`).
2. Download `ui-screenshots`, review each case visually.
3. Fix code, push, re-run. Repeat until clean.

Seeded states come from launch arguments handled in
`Sources/App/UITestSeed.swift` (`-uiTest`, `-uiTestSeedUpdate`,
`-uiTestSeedBackups`); they are inert in normal launches. Add new
cases by seeding the state, asserting elements, and attaching a
screenshot with the next numeric prefix.

## Release gate (batching principle)

Fixes aggregate on `main`; releases are single and deliberate:

1. Land all changes for the batch on `main` (no tag, no release).
2. Run this workflow manually; download `ui-screenshots` and
   review every case; unit + UI tests must pass.
3. Any UI/logic problem: fix on `main`, re-run the workflow.
   Repeat — this loop never bumps the version.
4. Only when screenshots are clean and tests are green: bump
   version, push one tag, the Release workflow ships exactly one
   version containing the whole batch.

This avoids fix-up release chains (0.1 -> 0.2 -> 0.3) for issues
the simulator screenshots would have caught.
