# enrich.awk: turn the merged gource custom log into a project-aware one.
#
# Input:  the sorted combined log, `timestamp|user|type|/path` (gource custom format).
# Output: `timestamp|user|type|/path|RRGGBB` on stdout, plus the optional CAPTIONS and
#         LEGEND files below.
#
# Two passes over the same file (`awk -f enrich.awk LOG LOG`): pass 1 ranks projects by
# activity inside the window, pass 2 rewrites each line.
#
# Variables (awk -v):
#   SINCE      epoch seconds; earlier events are dropped (0 keeps everything)
#   SUBROOTS   space-separated dirs whose children each count as a project
#              (e.g. "lab/ai-workbench/projects"); anything else is grouped by repo
#   REPOS      space-separated repo paths relative to the scan root, used to find a
#              file's repo (longest match) and to drop submodule gitlink pseudo-files
#   NOISE      regex of paths to drop (build output, caches). Read from the environment
#              (ENVIRON["NOISE"]): `-v` would eat the backslashes in `\.`
#   USER_MODE  author  - keep the real author, with aliases folded (AUTHOR_NAME)
#              project - the user is the project, so each project gets its own worker
#   AUTHOR_NAME the single name to fold all authors into in author mode ("" keeps them)
#   COLOUR     project - each project a hue, docs paler than code
#              none    - no colour column (gource colours by extension)
#   DEPTH      >0 collapses paths deeper than DEPTH dirs below the project root into
#              that dir (the filename is kept), which simplifies the tree; 0 = off
#   CAPTIONS   path of the gource caption file to write ("" = none): a headline per month
#              naming its three busiest projects, and a line for each project born later
#   LEGEND     path to write `rank|project|RRGGBB|events` lines to ("" = none)
#   MUTED_AFTER rank after which projects get a muted colour (default 28)

BEGIN {
    FS = "|"; OFS = "|"
    nr = split(REPOS, repo_list, " ")
    ns = split(SUBROOTS, sub_list, " ")
    if (MUTED_AFTER == "") MUTED_AFTER = 28
    if (DEPTH == "") DEPTH = 0
    NOISE = ENVIRON["NOISE"]
    for (i = 1; i <= nr; i++) is_repo["/" repo_list[i]] = 1
}

# project_of(path): sets globals P_KEY (display name) and P_ROOT (path prefix of the project).
function project_of(path,    i, best, r, s, rest, n, parts) {
    best = ""
    for (i = 1; i <= nr; i++) {
        r = "/" repo_list[i] "/"
        if (index(path, r) == 1 && length(r) > length(best)) best = r
    }
    P_ROOT = best; P_KEY = ""
    for (i = 1; i <= ns; i++) {
        s = "/" sub_list[i] "/"
        if (index(path, s) == 1) {
            rest = substr(path, length(s) + 1)
            if (index(rest, "/") > 0) {
                n = split(rest, parts, "/")
                P_ROOT = s parts[1] "/"; P_KEY = parts[1]
                return
            }
        }
    }
    if (best == "") { P_ROOT = "/"; P_KEY = "root"; return }
    n = split(best, parts, "/")
    P_KEY = parts[n - 1]
}

function hsv(h, s, v,    i, f, p, q, t, r, g, b) {
    h = (h % 360) / 60; i = int(h); f = h - i
    p = v * (1 - s); q = v * (1 - s * f); t = v * (1 - s * (1 - f))
    if (i == 0) { r = v; g = t; b = p } else if (i == 1) { r = q; g = v; b = p }
    else if (i == 2) { r = p; g = v; b = t } else if (i == 3) { r = p; g = q; b = v }
    else if (i == 4) { r = t; g = p; b = v } else { r = v; g = p; b = q }
    return sprintf("%02X%02X%02X", int(r * 255 + 0.5), int(g * 255 + 0.5), int(b * 255 + 0.5))
}

function is_doc(path) { return path ~ /\.(md|txt|rst|adoc|org)$/ || path ~ /\/(LICENSE|README|CHANGELOG)[^\/]*$/ }

function collapse(path, root,    rest, n, parts, out, i) {
    if (DEPTH <= 0) return path
    rest = substr(path, length(root) + 1)
    n = split(rest, parts, "/")
    if (n - 1 <= DEPTH) return path
    out = root
    for (i = 1; i <= DEPTH; i++) out = out parts[i] "/"
    return out parts[n]
}

function keep(line_ts, path) {
    if (SINCE > 0 && line_ts < SINCE) return 0
    if (path in is_repo) return 0          # submodule gitlink, collides with the repo's dir
    if (NOISE != "" && path ~ NOISE) return 0
    return 1
}

# ---- pass 1: rank projects by event count in the window, and per month
FNR == NR {
    if (!keep($1, $4)) next
    project_of($4)
    count[P_KEY]++
    mon = strftime("%Y-%m", $1)
    mcount[mon SUBSEP P_KEY]++
    next
}

FNR == 1 && !ranked {
    ranked = 1
    # selection sort by count, descending (a few dozen keys)
    n = 0
    for (k in count) keys[++n] = k
    for (i = 1; i <= n; i++) {
        m = i
        for (j = i + 1; j <= n; j++) if (count[keys[j]] > count[keys[m]]) m = j
        t = keys[i]; keys[i] = keys[m]; keys[m] = t
        rank[keys[i]] = i
        # golden-angle hues keep consecutive ranks far apart; alternate brightness doubles
        # the distinguishable set; the long tail is muted so it doesn't steal the eye.
        hue = (20 + (i - 1) * 137.508) % 360
        if (i <= MUTED_AFTER) {
            code_c[keys[i]] = hsv(hue, 0.85, (i % 2) ? 1.0 : 0.82)
            doc_c[keys[i]]  = hsv(hue, 0.35, 1.0)
        } else {
            code_c[keys[i]] = hsv(hue, 0.30, 0.60)
            doc_c[keys[i]]  = hsv(hue, 0.15, 0.70)
        }
        if (LEGEND != "") print i "|" keys[i] "|" code_c[keys[i]] "|" count[keys[i]] > LEGEND
    }
}

# top3(mon): the month's three busiest projects, "a  ·  b  ·  c"
function top3(mon,    k, parts, c, a, b, d, ca, cb, cd, out) {
    ca = cb = cd = 0; a = b = d = ""
    for (k in mcount) {
        split(k, parts, SUBSEP)
        if (parts[1] != mon) continue
        c = mcount[k]
        if (c > ca)      { d = b; cd = cb; b = a; cb = ca; a = parts[2]; ca = c }
        else if (c > cb) { d = b; cd = cb; b = parts[2]; cb = c }
        else if (c > cd) { d = parts[2]; cd = c }
    }
    out = a
    if (b != "") out = out "  ·  " b
    if (d != "") out = out "  ·  " d
    return out
}

# ---- pass 2: rewrite
{
    if (!keep($1, $4)) next
    project_of($4)
    user = $2
    if (USER_MODE == "project") user = P_KEY
    else if (AUTHOR_NAME != "") user = AUTHOR_NAME
    path = collapse($4, P_ROOT)
    if (COLOUR == "project") print $1, user, $3, path, (is_doc($4) ? doc_c[P_KEY] : code_c[P_KEY])
    else print $1, user, $3, path
    if (CAPTIONS == "") next
    if (seen_first == "") seen_first = $1
    # a headline at the first event of each month: its three busiest projects
    mon = strftime("%Y-%m", $1)
    if (mon != last_mon) {
        last_mon = mon
        print $1 "|" strftime("%B %Y", $1) "   —   " top3(mon) > CAPTIONS
    }
    # births: the repos that existed before the window all "appear" in its first days, so
    # announce only later ones, and only projects that matter in the window.
    if (!(P_KEY in born)) {
        born[P_KEY] = 1
        if ($1 - seen_first > 3 * 86400 && rank[P_KEY] <= MUTED_AFTER)
            print ($1 + 1) "|+ new: " P_KEY > CAPTIONS
    }
}
