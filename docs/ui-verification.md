# UI verification workflow

`.github/workflows/ui.yml` runs on a macOS simulator in GitHub
Actions (public repo, standard runners are free):

- Triggers: manual (`workflow_dispatch`) and release tags (`v*`).
  Not per push, to keep runs deliberate.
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
