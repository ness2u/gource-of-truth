# Audit — Gource of Truth

## 2026-11-30: the `projects` style (grouping by project)
- **Asked** by ness (11-02 todo, 11-29 session): over a year of history the folder structure matters, but the lines and dots
  did not show which projects were being worked on, and when.
- **Found:** 25 repos, ~81k events, 82% of them Aug–Nov 2026; one author under three names (so the user channel carried
  nothing); build output committed in audiophile and covenant (`target/`, `.cargo_cache/`, `*.o`); the scan root (the ledger)
  was harvested with a `//` prefix and its submodule gitlinks became pseudo-files on top of the repo dirs.
- **Built** `scripts/enrich.awk` (busybox-awk, two passes): colour per project (docs paler), the project as the worker,
  `SUBPROJECT_ROOTS` (ai-workbench's `projects/*`), collapse depth, a noise filter, month headlines and birth captions, a
  legend file. The runner burns the legend in with ffmpeg, holds the last frame, writes a poster PNG; the ledger gets its
  own `ledger/` branch. `STYLE=classic` keeps the old look. Defaults: a one-year window, 2 s/day, 60 fps.
- **Measured:** collapse depth 2 cuts the directory nodes from 5274 to 941 and a full-year render from 848 s to 512 s
  (same frames). Gource is the bottleneck; bloom, llvmpipe threads and the x264 preset barely move it. `--start-date` does
  not pre-build the tree, so chunked parallel rendering needs priming; left open in `todo.md`.
- **Rendered** `output/2026-11-30.mp4` (10:45, 255 MB) and `.png` with the defaults: about 11 min wall at about realtime
  (61 fps), against the 15-20 min of earlier renders.

## 2026-10-30: the "fresh render" todo closed as already done
- **Stamped** 2026-10-30T23:29:29Z. The sweep row (`wiki/tiny-tasks-2026-10-29/tasks.tsv`) asked for a fresh 2026 render on
  the premise that the last was 2026-01-11. `ls output/` shows ten 2026 renders, the latest `2026-10-20.mp4`.
  The todo is closed with that evidence, and nothing was rendered (no 30-minute CPU job on linux3 for a 10-day delta).

## 2026-08-17: SOP Sync (ledger-wide audit)
- Seeded `AGENTS.md`, `todo.md`, `audit.md`; corrected stale `lab/` path in readme
  (project lives at `projects/gource-of-truth/`).

## 2026-07-19
- fix(config): github filter never matched; EXTRA_IGNORES never reached container.

## 2026-01-11
- First recursive-hierarchy render produced (`output/2026-01-11.mp4`).
