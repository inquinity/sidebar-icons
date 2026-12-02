# Feature Specification: Glyph Folder Icon (a folder icon that travels with a glyph)

**Feature Branch**: `feat/glyph-folder-icon`

**Created**: 2026-11-28

**Status**: Draft, target release 0.5.0

**Input**: User description: "A custom glyph in the Glyph Library can carry an optional folder icon
(full-colour folder art), stored with the glyph. Add Folder offers to use it, off by default. It is
set when a drawing is made and from a Folder Icon… button on each library row. It survives
redrawing and is removed with the glyph. The existing Add Folder art step stays and also saves its
art onto the glyph. No configuration schema bump."

Background: [spec 004](../004-icon-groups/spec.md) (FR-010 to FR-015 govern the folder icon and
are unchanged) and [`folder-icon/`](../../folder-icon/README.md), a sample glyph and icon pair (the set was three until 2026-12-02).

**Owner decision (2026-11-28), amends 004 FR-017**: the Glyph Library and the applied folders are
separate. Reset All undoes what the app *applied* (sidebar icons, mappings, folder icons, copied
images, registrations) and MUST NOT delete the library: glyphs, their drawings and their folder
icons. Deleting library items is a separate step, one glyph at a time (Delete…). 0.3.0 and 0.4.0
deleted the library on Reset All; this feature changes that.

**Why this exists**: Importing a sample's `glyph.svg` through the library left its `icon.png`
behind, because the Glyph Library takes a drawing only. The owner chose to attach the icon to the
glyph rather than to the folder mapping, because the point of the app is to make each Favorite look
different, so a glyph is rarely re-used and a glyph and its folder icon are normally a pair.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Keep a folder icon with its glyph (Priority: P1)

The owner makes a glyph in the Glyph Library and, as an optional step, chooses full-colour folder
art for it. Later, from the library row, they can add, replace or remove that art without redrawing
the glyph. The row shows that the glyph has a folder icon.

**Why this priority**: Without this the sample icons stay lost and nothing else in the feature has
anything to offer.

**Independent Test**: Make a glyph with art, see the row say so; replace the art, then remove it;
redraw the glyph and confirm any art it has is kept.

**Acceptance Scenarios**:

1. **Given** New Drawing… from the Glyph Library, **When** the owner reaches the optional art step
   and chooses valid art, **Then** the glyph is built and its row shows a folder icon.
2. **Given** the same step, **When** the owner skips it, **Then** the glyph is built without one,
   exactly as in 0.4.0.
3. **Given** a glyph with no icon, **When** the owner uses Folder Icon… on its row and chooses
   valid art, **Then** the icon is stored with the glyph and the row shows it.
4. **Given** a glyph with an icon, **When** the owner replaces or removes it, **Then** the row
   shows the new art or none, and the glyph's drawing is unchanged.
5. **Given** a glyph with an icon, **When** the owner draws it again (New Drawing… on that glyph),
   **Then** the icon is kept.
6. **Given** art the app can't use (wrong type or too small), **When** it is chosen, **Then** the
   app says why, changes nothing, and keeps any earlier icon.

---

### User Story 2 - Offer the icon when a folder uses the glyph (Priority: P2)

When the owner maps a folder to a glyph that has a folder icon, Add Folder offers "Also use
<glyph>'s folder icon", unticked. Ticking it applies the same folder-icon behaviour as in 004: the
hidden-file and modification-date explanation first, confirmation before replacing an existing
custom icon, and restoration on Off, Remove and Reset All.

**Why this priority**: It is what makes the stored icon useful, and it needs Story 1 first.

**Independent Test**: Map a folder to a glyph that has an icon: the option appears unticked; leave
it unticked and the folder is untouched; tick it and the folder shows the icon, and Off restores
the folder's previous icon.

**Acceptance Scenarios**:

1. **Given** a glyph with an icon, **When** the owner chooses it for a folder, **Then** the folder
   icon option is offered, unticked, with the explanation 004 requires.
2. **Given** the option left unticked, **When** the mapping is saved, **Then** nothing in the
   folder changes.
3. **Given** the option ticked and the folder already has a custom icon, **When** the owner
   continues, **Then** the app asks before replacing it and keeps the old one for restoring.
4. **Given** a glyph with no icon, **When** the owner chooses it, **Then** no folder icon option
   is added beyond what 0.4.0 offers.
5. **Given** a folder icon that came from a glyph, **When** the owner turns it off, removes the
   mapping or resets, **Then** the folder's earlier icon is restored by the same rules as 004.

---

### User Story 3 - The Add Folder art step also fills the glyph (Priority: P3)

When the owner draws a glyph from Add Folder and chooses art in that wizard's art step, the art is
also saved with the glyph, so it is not lost when the folder mapping changes.

**Why this priority**: It closes the gap that lost the sample icons through the other path, and
the work is small once Story 1 exists.

**Independent Test**: In Add Folder, draw a glyph and choose art; open the Glyph Library and see
the glyph row show a folder icon.

**Acceptance Scenarios**:

1. **Given** Add Folder with a new drawing and art chosen, **When** the glyph is built, **Then**
   the glyph carries the art and the folder mapping uses it as 004 describes.
2. **Given** the art step skipped, **When** the glyph is built, **Then** the glyph has no icon.

---

### User Story 4 - Reset All leaves the Glyph Library alone (Priority: P2)

The owner clicks Reset All to put every Favorite and folder back as it was. The Glyph Library,
with every glyph, its drawing and its folder icon, is still there afterwards, ready to be used
again. Removing a glyph from the library is a separate, deliberate step (Delete…, one at a time).

**Why this priority**: Reset All is the "undo what you applied" button; losing hand-made drawings
to it is data loss, and it makes Stories 1 to 3 pointless (the icon would not survive the reset).

**Independent Test**: Create two glyphs (one with an icon), map folders to them, click Reset All;
the folders and Favorites are back to normal and both glyphs, with the icon, are still in the
library and can be applied again.

**Acceptance Scenarios**:

1. **Given** glyphs in the library and folders using them, **When** the owner confirms Reset All,
   **Then** every mapping, sidebar override, folder icon and copied image is undone, and every
   glyph remains with its drawing and folder icon.
2. **Given** Reset All has run, **When** the owner maps a folder to a kept glyph, **Then** it
   works as before and, if the glyph has an icon, the folder-icon tick is offered again.
3. **Given** Reset All has run, **When** the owner deletes a glyph with Delete…, **Then** that
   glyph and its icon are removed and the others are untouched.
4. **Given** the Reset All confirmation, **When** it is shown, **Then** it says that the Glyph
   Library is kept.

---

### Edge Cases

- Deleting a glyph removes its stored icon. A folder that already shows the icon keeps showing it
  until its own folder-icon setting is turned off or removed (004 FR-014 then applies).
- Reset All keeps every glyph, drawing and folder icon (Story 4). If the configuration can't be
  read at all (an unsupported schema), the library can't be read either; Reset All then still
  undoes what the ledger recorded and leaves the `Glyphs/` files alone. [Default chosen; the owner
  may prefer that an unreadable configuration is kept as well, see the plan's open question.]
- Replacing a glyph's icon does not change folders that already use the old one; they keep what
  they have until the owner turns their folder icon off and on again.
- A glyph icon whose stored copy has gone missing is treated as no icon, and the row says so
  instead of failing.
- A 0.4.0 configuration loads unchanged: every glyph simply has no icon.
- Removing an icon from a glyph that is in use leaves the folders that use the glyph untouched.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: A custom glyph MUST be able to carry one optional folder icon, kept by the app with
  the glyph and not depending on the original file afterwards (004 FR-012 applies to its format).
- **FR-002**: New Drawing… MUST include an optional step for the folder icon that can be skipped.
- **FR-003**: Each Glyph Library row MUST offer Folder Icon… to add, replace or remove the icon,
  without redrawing, and MUST show whether the glyph has one.
- **FR-004**: Redrawing a glyph MUST keep its folder icon.
- **FR-005**: Choosing a glyph that has a folder icon in Add Folder MUST offer the folder icon,
  off by default; the 004 FR-011 to FR-015 rules (explanation, confirmation, recording,
  restoration, fingerprint) MUST hold unchanged.
- **FR-006**: Art the app can't use MUST be refused with a reason, leaving the glyph and any
  earlier icon unchanged.
- **FR-007**: Deleting a glyph MUST remove its stored icon; it MUST NOT change a folder's icon
  except through 004 FR-014.
- **FR-008**: The Add Folder art step MUST also save its art onto the glyph it builds.
- **FR-009**: A configuration written by 0.4.0 MUST load without a prompt or Reset All, every
  glyph having no icon; the configuration schema version MUST NOT change.
- **FR-011**: Reset All MUST keep the Glyph Library: every glyph, its drawing, its built symbol and
  its folder icon, so the glyphs can be applied again. It MUST still undo everything applied
  (004 FR-017: sidebar overrides, registered icon definitions, folder icons, mappings, copied
  images). This replaces 004 FR-017's "delete the stored drawings, art and built glyphs".
- **FR-012**: The Reset All confirmation MUST say that the Glyph Library is kept.
- **FR-010**: Every file the feature stores MUST be listed in the documentation of what the app
  writes (constitution Principle I).

### Key Entities

- **Glyph folder icon**: an optional full-colour image belonging to one custom glyph, kept with the
  glyph and following the glyph through redrawing, replacing and deletion.
- **Custom glyph**: as in 004, now with at most one folder icon.
- **Folder icon setting**: as in 004; it may now take its art from a glyph's icon, and is
  otherwise unchanged.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The sample pair in `folder-icon/` (originally three) can be set up (glyph and icon) in
  one pass through New Drawing…, with no later step needed to attach the icon.
- **SC-002**: Mapping a folder to a glyph that has an icon takes no more steps than 0.4.0 plus
  one optional tick.
- **SC-003**: With the option left unticked, no folder's contents, icon or modification date
  changes (checked on the sample).
- **SC-004**: A 0.4.0 configuration with glyphs opens in 0.5.0 with every glyph intact and no
  prompts.
- **SC-005**: Deleting a glyph leaves no stored glyph icon behind, and after Reset All every
  glyph in the library is still present with its drawing and icon.

## Assumptions

- Folder art formats and sizes are those of 004 FR-012; this feature adds no new format.
- The owner is the primary user, has Xcode, and re-uses a glyph rarely, so no glyph picker for
  icons shared between folders is needed.
- A folder that already shows a glyph's old icon is not updated automatically when the glyph's
  icon changes (see Edge Cases); doing so would change folders without a fresh opt-in.
- Out of scope: attaching icons to system glyphs or full-colour styles, sharing one icon among
  several glyphs, and importing a glyph and icon together from one file.

## Amendment (0.5.2): ticked by default

The owner expected the art picked for a glyph to be applied when the glyph is used in Add Folder.
Choosing a glyph that has a folder icon now **ticks** "Also use <glyph>'s folder icon", with the
explanation beside it; unticking skips it. This replaces "unticked / off by default" in Story 2, FR
and SC-003 above: with the option unticked by the user, no folder's contents, icon or modification
date change. Everything else (the 004 explanation, the replace question, recording, restore) is
unchanged. Constitution principle III was clarified to 1.2.1 to say a visible, explained, pre-ticked
option is the opt-in.
