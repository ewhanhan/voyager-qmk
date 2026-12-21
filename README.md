# voyager-qmk

ZSA Voyager 40-key firmware — Oryx layout with custom QMK features.

- [Oryx layout](https://configure.zsa.io/voyager/layouts/oB6Ww/latest/0)
- [How this works](https://blog.zsa.io/oryx-custom-qmk-features)
- Forked from [poulainpi/oryx-with-custom-qmk](https://github.com/poulainpi/oryx-with-custom-qmk)

## Usage

**Add custom QMK features** by editing files in `oB6Ww/` (`config.h`, `keymap.c`, `rules.mk`) per the [QMK docs](https://github.com/qmk/qmk_firmware/tree/master/docs/features). Commit and push to `main`.

**Edit layout in Oryx** as usual — add a note in the "Some notes about what you changed" field (used as the commit message), then click **Compile this layout**.

**Build firmware** by running `scripts/build.sh` (it works from any folder) — this triggers the GitHub Action, waits for it to finish, pulls the merged changes, and downloads the firmware to `voyager_oB6Ww/`. Then flash that file with [Keymapp](https://www.zsa.io/flash#flash-keymapp). The script runs `gh` as the repo owner's account even if another account is active; set `GH_TOKEN` to override.

**Automatic sync** — the "Sync from Oryx" workflow runs daily at 09:17 UTC. If Oryx has a compiled change that isn't on the `oryx` branch yet, it starts the build and fails if the build fails, so GitHub emails you. To check by hand whether GitHub is behind Oryx:

```sh
GH_REPO=ewhanhan/voyager-qmk scripts/sync-from-oryx.sh --dry-run oB6Ww voyager
```

GitHub turns off scheduled workflows after 60 days without repository activity. Turn it back on from the workflow's page in the Actions tab, or with `gh workflow enable sync-from-oryx.yml` as the repo owner.
