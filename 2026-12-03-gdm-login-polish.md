# GDM greeter polish — avatar inset, focus ring and faint hints

**Live** as of 2026-12-03. The installed extension files now match the repo and
`verify.sh` passes.

The compact 44 px greeter left three small visual defects:

- the sole avatar in the user-list pill sat visibly further from the pill's left
  edge than the avatar in the password row;
- the focused password pill looked about 3 px thick instead of 1 px;
- the `Password` hint and the `>` submit chevron read brighter than the rest of
  the muted UI.

---

## Root cause

**Avatar inset.** `_styleUserItem()` centred the inner user layout inside the
button's fixed 149 px content box:

```js
layout.x_expand = false;
layout.x_align = Clutter.ActorAlign.CENTER;
```

The layout's natural width is 132 px, so centring added about 8 px before the
avatar — the item's 6 px left padding plus 1 px border became roughly 15 px.
The password row uses the user widget directly as the pill, so its content
starts at the padding edge and the avatar sits at 7 px.

**Focus ring.** The entry's own border was already 1 px, but the Shell theme
adds a focused `StEntry` inset shadow on top:

```
border: 1px rgba(255, 255, 255, 0.32)
box-shadow: inset ... spread 2px  (stock focus rule)
```

Removing only the border color left the 2 px shadow visible, which read as a
3 px highlight.

**Hint and chevron.** The placeholder is a `StLabel.hint-text`; the stock theme
resolves it to `rgba(250, 250, 251, 0.7)`, and the extension did not override
it. The next button was explicitly set to 62% white. Both rendered at:

```
hint:     #fafafbb3
chevron:  #ffffff9e
```

---

## What changed

- `gdm-login-parity/gdm-background@luis.local/extension.js`:
  `_styleUserItem()` now lets the layout fill the button and start-aligns the
  user widget (`x_expand = true`, `x_align = FILL`, widget `START`). The pill as
  a whole stays centred; only its contents stop drifting.
- `gdm-login-parity/gdm-background@luis.local/stylesheet.css`:
  - `box-shadow: none !important` on `.login-dialog-prompt-entry` and its
    `:focus` state, leaving the single 1 px border;
  - a prompt-scoped `StLabel.hint-text` rule at `rgba(255, 255, 255, 0.45)`;
  - the next-button chevron lowered from 62% to 45% white.
- `gdm-login-parity/install.sh`: asset paths now resolve the invoking user's
  home through `SUDO_USER` (falling back to `$HOME`, overridable with
  `ASSET_HOME`) instead of reading `/root` when started with `sudo`.

45% white matches the hint color WhiteSur uses for login entries, so the entry
text, hint and chevron now share one muted level.

---

## Files

| | |
|---|---|
| `gdm-login-parity/gdm-background@luis.local/extension.js` | start-aligns the solo user pill's contents |
| `gdm-login-parity/gdm-background@luis.local/stylesheet.css` | 1 px focus ring, 45% hint and chevron |
| `gdm-login-parity/install.sh` | resolves user assets under sudo |
| `gdm-login-parity/README.md` | documents the inset, focus state and sudo install |
| `README.md` | index entry for this note |

---

## Verification

Headless GDM 51.1, same 1920×1080 virtual monitor as the rebuild:

```
solo item@95,438 avatar@102,445 promptAvatar@746,963
solo avatarInset=7 promptAvatarInset=7
focus shadow=none next=#ffffff73
```

The solo avatar moved from 15 px to 7 px, the same inset as the password row.
The focused entry reports no box shadow, and the hint and chevron resolve to
`#ffffff73` (45% white).

```bash
node --check gdm-background@luis.local/extension.js
cd gdm-login-parity && ./verify.sh
```

`verify.sh` checks the CSS tokens and package layout; it does not measure
actors, so the headless run above is the geometric proof.

---

## Rollback

```bash
cd ~/Documents/fedora-changes
git revert <this note's commits>
sudo ./gdm-login-parity/install.sh ~/Pictures/wpp.jpg
```

Then log out and back in.

---

## Known gaps

- The hint and chevron share the 45% value in two separate rules; there is no
  single token, so retuning one means editing both.
- `install.sh` now finds the right home under sudo, but still expects sudo to be
  usable non-interactively once started (it calls `sudo -v` up front).
