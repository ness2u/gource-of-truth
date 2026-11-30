# Gource of Truth

> **"Ex Diversis, Unum Gource"** (From many, one Gource)

The **Gource of Truth** is the definitive, ego-driven visualization of a fragmented digital empire. It collapses a lifetime of scattered git repositories into a single, cinematic "pseudo-monorepo" reality. This is a visual reckoning—a fluid-motion proof of work that harvests every commit across every workspace to show that the chaos was actually a masterpiece in progress.

It isn't just a video; it is a rhythmic, high-velocity ode to the sheer scale of code you have brought into this world.

## The Technology

Powered by an **Alpine Linux** headless rendering engine, this tool utilizes:
*   **Gource**: For turning metric-level commits into liquid gold.
*   **FFmpeg**: For high-quality, 60fps video encoding.
*   **Podman/Docker**: To keep your host machine clean while doing the heavy lifting.
*   **Custom Bash Tooling**: To discover, filter, and merge disjointed git histories into a unified timeline.

## Project Structure

```text
projects/gource-of-truth/
├── docker/                 # Container definition (Dockerfile)
├── output/                 # Generated video artifacts (mp4)
├── scripts/                # Management tools and internal logic
│   ├── common.sh           # Shared library for repo discovery
│   ├── enrich.awk          # Makes the merged log project-aware (colour, workers, captions)
│   ├── internal-runner.sh  # The engine running inside the container
│   ├── super-git-pull.sh   # Mass-updater
│   ├── super-git-push.sh   # Mass-pusher
│   └── super-git-status.sh # Mass-reporter
├── got.conf                # Configuration (ignores, subprojects, noise filter)
├── readme.md               # You are here
└── super-gource.sh         # Main entry point for video generation
```

## Quick Start

### Prerequisites
*   Podman (or Docker)
*   A folder containing all your git repositories (e.g., `~/git/`).

### Setup
1.  Clone this repository alongside your other projects (e.g., inside `~/git/`).
2.  Review `got.conf` to configure ignored repositories.

### Generating the Visualization
Run the wrapper script, optionally specifying the root directory to scan (defaults to `../../`):

```bash
./super-gource.sh [PATH_TO_SCAN]
```

Examples:
```bash
./super-gource.sh ~/git
./super-gource.sh ~/git/projects
```

You can customize the rendering using environment variables:

```bash
START_DATE="2023-01-01" RESOLUTION="1280x720" ./super-gource.sh
SECONDS_PER_DAY=1 FPS=30 ./super-gource.sh ~/git      # shorter video, fewer frames to render
STYLE=classic ./super-gource.sh ~/git                  # the old look
```

| Variable | Default | What it does |
| :--- | :--- | :--- |
| `START_DATE` | one year ago | First day shown (`YYYY-MM-DD`); earlier history is dropped |
| `RESOLUTION` | `1920x1080` | Output size; fonts and the legend scale with the height |
| `FPS` | `60` | Output framerate. Gource is the bottleneck, so 30 should roughly halve the render time |
| `SECONDS_PER_DAY` | `2` | Playback speed; quiet stretches are auto-skipped |
| `STYLE` | `projects` | `projects` (below) or `classic` (colour by extension, real author, full depth) |
| `COLLAPSE_DEPTH` | `2` | Files deeper than this many dirs below their project fold into that dir. `0` = full depth |
| `USER_MODE` | `project` | `project`: each project is its own named worker. `author`: the real author (`AUTHOR_NAME` folds aliases into one name) |
| `LEDGER_NAME` | `ledger` | Branch name for the scan root's own repo (empty = leave its files on the root node) |
| `LEGEND_ROWS` | `18` | Projects listed in the colour legend |
| `HOLD_SECONDS` | `6` | How long the finished tree is held at the end |
| `TITLE` | `gource of truth · ~/git` | Corner title |
| `X264_PRESET` | `medium` | Encoder preset (barely affects total time) |

`SUBPROJECT_ROOTS` and `NOISE_REGEX` live in `got.conf` (env overrides them too).

### The `projects` style

A year of the estate is ~20k files across ~25 repos, all committed by one person under three
names, so out of the box the author channel says nothing and every repo looks alike. The `projects`
style rewrites the merged log before gource sees it (`scripts/enrich.awk`):

*   **Colour by project.** Every file takes its project's hue (docs paler than code), so each
    project reads as one coloured cluster. Hues are handed out by activity rank on the golden
    angle, so the busiest projects are the most distinct; the long tail is muted.
*   **The project is the worker.** Each project gets its own labelled avatar that flies to its files,
    so you can see which projects are being worked on, and when several are worked on at once.
*   **Subprojects.** Children of `SUBPROJECT_ROOTS` (e.g. `lab/ai-workbench/projects/*`) are
    projects in their own right: ipsa-agent, loch-nessh, shtoned...
*   **Collapse depth.** Deep paths fold into their depth-2 directory, so every project becomes a
    compact cluster instead of a long tangle. No file is dropped (context stays), and with ~80% fewer
    directory nodes the render is ~40% faster.
*   **Noise filter.** Committed build output (`target/`, `.cargo_cache/`, `*.o`, `*.rmeta`...) is dropped.
*   **Captions.** A headline at each month naming its three busiest projects, and a `+ new:` line
    when a project is born.
*   **Legend + poster.** The top projects and their colours are burned in by ffmpeg; the final frame
    is held and saved as `output/YYYY-MM-DD.png`.

This will:
1.  Build the container image.
2.  Mount the target directory to `/src` inside the container.
3.  **Recursively scan** the target for all git repositories (including **submodules**), respecting the exclusion rules in `got.conf`.
4.  Render the evolution video to `output/YYYY-MM-DD.mp4`, and its final frame to `output/YYYY-MM-DD.png`.

## Empire Management Tools

We include a suite of "Super" tools to manage your multi-repo empire. These scripts utilize the same `got.conf` and `common.sh` discovery logic as the visualizer.

**Note:** All scripts accept an optional `[PATH_TO_SCAN]` argument, defaulting to `../../`.

### `scripts/super-git-status.sh`
Scans all tracked repositories and gives you a unified status report (Dirty, Ahead, Behind, Synced).

```bash
./scripts/super-git-status.sh [PATH_TO_SCAN]
```

### `scripts/super-git-pull.sh`
Attempts to safely update all tracked repositories. Skips dirty repos, those without upstreams, or those that have diverged.

```bash
./scripts/super-git-pull.sh [PATH_TO_SCAN]
```

### `scripts/super-git-push.sh`
Safely pushes changes for all repositories that are ahead of their upstream.
*   **Skips:** Dirty repos, diverged histories, or repos with no upstream.
*   **Pushes:** Only if the local branch is strictly ahead of remote.

```bash
./scripts/super-git-push.sh [PATH_TO_SCAN]
```

## Configuration
Edit `got.conf` to control the scan scope:
*   `IGNORE_NAMES`: Space-separated list of path components to exclude. If a repository's path contains any of these names (e.g., `node_modules`, `reference-src`, `work`), it will be skipped.
