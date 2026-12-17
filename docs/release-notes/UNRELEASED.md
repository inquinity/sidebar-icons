# Unreleased

<!--
Add a bullet below in the same commit as any change a user would notice: the test for every line is
whether a reader cares. Reader value only, not internal housekeeping and not what was declined. At release,
scripts/compose-release-notes.sh builds <version>.md from this file; this comment and the heading above
are dropped.
-->

- **Apply Now applies its own row.** The Apply Now button on a row now sets that folder's sidebar
  icon only. Before, it applied every folder, which could change rows you didn't click.
- **Apply All.** A new button at the bottom of the window sets the sidebar icon of every folder
  that is turned on, without restarting Finder, for example after a macOS update removed them.
  The window's minimum width grows to fit it.
