# Unreleased

<!--
Add a bullet below in the same commit as any change a user would notice: the test for every line is
whether a reader cares. Reader value only, not internal housekeeping and not what was declined. At release,
scripts/compose-release-notes.sh builds <version>.md from this file; this comment and the heading above
are dropped.
-->

- **Dev builds through Homebrew.** `brew install --cask inquinity/tap/sidebar-icons@dev` follows the
  newest of the latest release and the latest dev build, so you can try changes before they are
  released. It replaces the `sidebar-icons` cask rather than sitting beside it; see the README.
- **Re-apply after a macOS update.** Refresh Finder is now **Re-apply & Restart Finder**, and its
  dialog says what it does: it sets every folder's sidebar icon again, then restarts Finder. Use it
  when a macOS update has removed the icons. The window's minimum width grows a little so the
  whole label fits.
- **Verified on macOS 27.3 (26C62).** The warning banner no longer shows there, and on other
  builds it names macOS versions, not only build codes, and says how to bring missing icons back.
