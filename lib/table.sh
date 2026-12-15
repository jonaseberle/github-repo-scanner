# shellcheck shell=bash
# Sourced by gh-dep-scanner.sh: The result table and the summary.

# Print $2 in lines of at most $1 characters. Break at spaces where possible.
wrap_text() {
    local width="$1" text="$2" line="" word
    # A width below 1 would never end the loop below.
    if [[ $width -lt 1 ]]; then
        width=1
    fi
    if [[ ${#text} -le $width ]]; then
        echo "$text"
        return
    fi
    # read, not "for word in $text": a version like "3.*" must not glob.
    local -a words
    read -r -a words <<< "$text"
    for word in "${words[@]}"; do
        while [[ ${#word} -gt $width ]]; do
            if [[ -n "$line" ]]; then
                echo "$line"
                line=""
            fi
            echo "${word:0:$width}"
            word="${word:$width}"
        done
        if [[ -z "$line" ]]; then
            line="$word"
        elif [[ $((${#line} + 1 + ${#word})) -le $width ]]; then
            line="$line $word"
        else
            echo "$line"
            line="$word"
        fi
    done
    if [[ -n "$line" ]]; then
        echo "$line"
    fi
}

# Like wrap_text, but break a path after a "/".
wrap_path() {
    local width="$1" rest="$2" line="" part
    # A width below 1 would never end the loop below.
    if [[ $width -lt 1 ]]; then
        width=1
    fi
    while [[ -n "$rest" ]]; do
        if [[ "$rest" == */* ]]; then
            part="${rest%%/*}/"
            rest="${rest#*/}"
        else
            part="$rest"
            rest=""
        fi
        if [[ -n "$line" && $((${#line} + ${#part})) -gt $width ]]; then
            echo "$line"
            line=""
        fi
        line+="$part"
        # A part that is longer than the line is split.
        while [[ ${#line} -gt $width ]]; do
            echo "${line:0:$width}"
            line="${line:$width}"
        done
    done
    echo "$line"
}

# The branches with a version, one "<url> <branch>" per line, for row_note.
FOUND_BRANCHES=""

set_found_branches() {
    local i
    FOUND_BRANCHES=$'\n'
    for i in "${!RESULT_STATUS[@]}"; do
        case "${RESULT_STATUS[$i]}" in
            affected | not_affected | unchecked | found) FOUND_BRANCHES+="${RESULT_URLS[$i]} ${RESULT_BRANCHES[$i]}"$'\n' ;;
        esac
    done
}

# Set ROW_NOTE to the note before the URL of row $1: a row without a version
# whose branch has a version in another path. Needs set_found_branches.
# A variable, not output: no subshell for each row.
row_note() {
    ROW_NOTE=""
    case "${RESULT_STATUS[$1]}" in
        no_file | not_in_file)
            if [[ "$FOUND_BRANCHES" == *$'\n'"${RESULT_URLS[$1]} ${RESULT_BRANCHES[$1]}"$'\n'* ]]; then
                ROW_NOTE="(found in diff.path) "
            fi
            ;;
    esac
}

# Set TOPICS_LABEL to " [a, b]" for the topics $1 (separated by spaces), and
# TOPICS_STYLED to it with colors: light, a topic that matches --topics bold.
# An empty regex matches every topic: then none is bold.
topics_label() {
    local topic
    TOPICS_LABEL="" TOPICS_STYLED=""
    for topic in $1; do
        TOPICS_LABEL+=", $topic"
        if [[ -n "$TOPICS_FILTER" && "$topic" =~ $TOPICS_FILTER ]]; then
            TOPICS_STYLED+=", $NC$COLOR_TOPIC_MATCH$topic$NC$COLOR_TOPICS"
        else
            TOPICS_STYLED+=", $topic"
        fi
    done
    TOPICS_LABEL=" [${TOPICS_LABEL#, }]"
    TOPICS_STYLED=" $COLOR_TOPICS[${TOPICS_STYLED#, }]$NC"
}

# The mark after the URL of a fork.
FORK_MARK=" [fork]"

# Set URL_WIDTH to the width of the URL cell of row $1: the note of
# row_note, the URL, the fork mark and the topics.
url_cell_width() {
    row_note "$1"
    URL_WIDTH=$((${#ROW_NOTE} + ${#RESULT_URLS[$1]}))
    if [[ ${RESULT_FORK[$1]} -eq 1 ]]; then
        URL_WIDTH=$((URL_WIDTH + ${#FORK_MARK}))
    fi
    if [[ -n "${RESULT_TOPICS[$1]}" ]]; then
        local label=" [${RESULT_TOPICS[$1]// /, }]"
        URL_WIDTH=$((URL_WIDTH + ${#label}))
    fi
}

# Set URL_CELL to the URL cell $2 in the color $1. Its first $3 characters
# are the note of row_note, in the default style. With the topics $5, the
# URL has $4 characters, and the topics follow it (see topics_label).
color_url_cell() {
    if [[ -z "${5:-}" ]]; then
        URL_CELL="${2:0:$3}$1${2:$3}$NC"
        return
    fi
    topics_label "$5"
    URL_CELL="${2:0:$3}$1${2:$3:$4}$NC$TOPICS_STYLED${2:$(($3 + $4 + ${#TOPICS_LABEL}))}"
}

# Column widths, set by set_column_widths.
URL_COLUMN_WIDTH=55
VERSION_COLUMN_WIDTH=15
PATH_COLUMN_WIDTH=4
BRANCH_COLUMN_WIDTH=6
PACKAGE_COLUMN_WIDTH=7

# Fit the columns to the longest values and to the terminal width.
# If the row is too wide, fit_columns chooses the widths.
set_column_widths() {
    local i width url_width=8 version_width=7 path_width=0 branch_width=0 package_width=7
    set_found_branches
    for i in "${!RESULT_STATUS[@]}"; do
        # A hidden row must not widen a column.
        if ! row_shown "$i"; then
            continue
        fi
        url_cell_width "$i"
        if [[ $URL_WIDTH -gt $url_width ]]; then
            url_width=$URL_WIDTH
        fi
        if [[ ${#RESULT_VERSIONS[$i]} -gt $version_width ]]; then
            version_width=${#RESULT_VERSIONS[$i]}
        fi
        # The "!" of a conflict (see print_row).
        width=${#RESULT_PATHS[$i]}
        if [[ ${RESULT_CONFLICT[$i]} -eq 1 ]]; then
            width=$((width + 1))
        fi
        if show_path_column && [[ $width -gt $path_width ]]; then
            path_width=$width
        fi
        # The branch with its status, as print_row shows it.
        if show_branch_column; then
            branch_label "${RESULT_BRANCHES[$i]}" "${RESULT_BRANCH_STATUS[$i]}"
            if [[ ${#BRANCH_LABEL} -gt $branch_width ]]; then
                branch_width=${#BRANCH_LABEL}
            fi
        fi
        if [[ ${#RESULT_PACKAGES[$i]} -gt $package_width ]]; then
            package_width=${#RESULT_PACKAGES[$i]}
        fi
    done

    # Space for the cells: the terminal width minus the gaps and the visibility.
    # Keep the last column free: some terminals wrap a line that fills it.
    local available=$((TERM_COLUMNS - 3))
    # The " *" of an affected row.
    if [[ -n "$AFFECTED" ]]; then
        available=$((available - 2))
    fi
    if show_path_column; then
        available=$((available - 1))
        if [[ $path_width -lt 4 ]]; then
            path_width=4
        fi
    fi
    if show_branch_column; then
        available=$((available - 1))
        if [[ $branch_width -lt 6 ]]; then
            branch_width=6
        fi
    fi
    if [[ $SHOW_VISIBILITY -eq 1 ]]; then
        available=$((available - 11))
    fi
    if show_pushed_column; then
        available=$((available - 1 - TIME_WIDTH))
    fi
    if show_created_column; then
        available=$((available - 1 - TIME_WIDTH))
    fi
    if show_first_commit_column; then
        available=$((available - 1 - FIRST_COMMIT_WIDTH))
    fi
    if show_first_author_column; then
        first_author_width
        available=$((available - 1 - FIRST_AUTHOR_COLUMN_WIDTH))
    fi
    # The list of repositories has no PACKAGE and VERSION, and so no gaps for them.
    if ! show_package_columns; then
        package_width=0 version_width=0
        available=$((available + 2))
    fi

    if [[ $((url_width + branch_width + path_width + package_width + version_width)) -gt $available ]]; then
        read -r url_width branch_width path_width package_width version_width < <(fit_columns "$available" \
            "$url_width" "$branch_width" "$path_width" "$package_width" "$version_width")
    fi

    URL_COLUMN_WIDTH=$url_width
    VERSION_COLUMN_WIDTH=$version_width
    PATH_COLUMN_WIDTH=$path_width
    BRANCH_COLUMN_WIDTH=$branch_width
    PACKAGE_COLUMN_WIDTH=$package_width
}

# Print the column widths "url branch path package version" for the shown
# rows with the fewest lines in the table, as print_row prints them:
# a URL or branch that is too wide gets its own line, a path or package wraps
# after a "/", a version at spaces. $1: the space for the cells, $2-$6: the
# widest values. Tries the 8 largest widths that occur in each of the URL,
# branch and path columns. Package and version get the rest.
fit_columns() {
    local i
    # Identical rows are counted once, with their number.
    # Short option: BSD uniq (macOS) has no --count.
    for i in "${!RESULT_STATUS[@]}"; do
        if ! row_shown "$i"; then
            continue
        fi
        local path="" label=""
        url_cell_width "$i"
        if show_path_column; then
            path="${RESULT_PATHS[$i]}"
            if [[ ${RESULT_CONFLICT[$i]} -eq 1 ]]; then
                path+="!"
            fi
        fi
        if show_branch_column; then
            branch_label "${RESULT_BRANCHES[$i]}" "${RESULT_BRANCH_STATUS[$i]}"
            label="$BRANCH_LABEL"
        fi
        printf '%s\t%s\t%s\t%s\t%s\n' "$URL_WIDTH" "${#label}" "$path" "${RESULT_PACKAGES[$i]}" "${RESULT_VERSIONS[$i]}"
    done | sort | uniq -c | awk -v available="$1" -v columns="$TERM_COLUMNS" \
        -v max_url="$2" -v max_branch="$3" -v max_path="$4" -v max_package="$5" -v max_version="$6" \
        -v show_branch="$(show_branch_column && echo 1 || echo 0)" -v show_path="$(show_path_column && echo 1 || echo 0)" '
        # The lines of wrap_path.
        function path_lines(text, width,   key, n, used, rest, part, slash) {
            key = text SUBSEP width
            if (key in PATH_LINES) return PATH_LINES[key]
            n = 0; used = 0; rest = text
            while (rest != "") {
                slash = index(rest, "/")
                if (slash > 0) { part = substr(rest, 1, slash); rest = substr(rest, slash + 1) }
                else { part = rest; rest = "" }
                if (used > 0 && used + length(part) > width) { n++; used = 0 }
                used += length(part)
                while (used > width) { n++; used -= width }
            }
            return PATH_LINES[key] = n + 1
        }
        # The lines of wrap_text.
        function text_lines(text, width,   key, n, words, count, j, word, line) {
            if (length(text) <= width) return 1
            key = text SUBSEP width
            if (key in TEXT_LINES) return TEXT_LINES[key]
            n = 0; line = ""
            count = split(text, words, " ")
            for (j = 1; j <= count; j++) {
                word = words[j]
                while (length(word) > width) {
                    if (line != "") { n++; line = "" }
                    n++; word = substr(word, width + 1)
                }
                if (line == "") line = word
                else if (length(line) + 1 + length(word) <= width) line = line " " word
                else { n++; line = word }
            }
            if (line != "") n++
            return TEXT_LINES[key] = n
        }
        # The 8 largest values of list[1..n] from at least low, and low: in LIST, largest first.
        function candidates(list, n, low,   seen, i, j, k, value, tmp) {
            delete LIST; k = 0
            for (i = 1; i <= n; i++) {
                value = list[i]
                if (value > low && !(value in seen)) { seen[value] = 1; LIST[++k] = value }
            }
            for (i = 2; i <= k; i++) for (j = i; j > 1 && LIST[j] > LIST[j - 1]; j--) { tmp = LIST[j]; LIST[j] = LIST[j - 1]; LIST[j - 1] = tmp }
            if (k > 8) k = 8
            LIST[++k] = low
            return k
        }
        {
            # "uniq -c": the number, then the fields of the row.
            count = $1; line = $0; sub(/^ *[0-9]+ /, "", line)
            split(line, field, "\t")
            rows++; WEIGHT[rows] = count + 0
            URL[rows] = field[1] + 0; BRANCH[rows] = field[2] + 0
            PATH[rows] = field[3]; PACKAGE[rows] = field[4]; VERSION[rows] = field[5]
            urls[rows] = URL[rows]; branches[rows] = BRANCH[rows]; paths[rows] = length(PATH[rows])
        }
        END {
            min_url = max_url < 20 ? max_url : 20
            min_branch = max_branch < 12 ? max_branch : 12
            min_path = max_path < 12 ? max_path : 12
            min_package = max_package < 12 ? max_package : 12
            min_version = max_version < 10 ? max_version : 10
            nu = candidates(urls, rows, min_url); for (i = 1; i <= nu; i++) CU[i] = LIST[i]
            nb = 1; CB[1] = max_branch
            if (show_branch) { nb = candidates(branches, rows, min_branch); for (i = 1; i <= nb; i++) CB[i] = LIST[i] }
            np = 1; CP[1] = max_path
            if (show_path) { np = candidates(paths, rows, min_path); for (i = 1; i <= np; i++) CP[i] = LIST[i] }

            best = -1
            for (a = 1; a <= nu; a++) for (b = 1; b <= nb; b++) for (c = 1; c <= np; c++) {
                u = CU[a]; w = CB[b]; p = CP[c]
                rest = available - u - w - p
                # Shrink the package first, or the version first.
                for (m = 1; m <= 2; m++) {
                    k = max_package; v = max_version
                    if (k + v <= rest) {
                        if (m == 2) continue
                    } else if (m == 1) {
                        k = rest - v
                        if (k < min_package) { k = min_package; v = rest - k }
                    } else {
                        v = rest - k
                        if (v < min_version) { v = min_version; k = rest - v }
                    }
                    if (k < min_package || v < min_version) continue
                    total = 0
                    for (r = 1; r <= rows && (best < 0 || total < best); r++) {
                        cells = text_lines(VERSION[r], v)
                        n = path_lines(PACKAGE[r], k); if (n > cells) cells = n
                        if (show_path) { n = path_lines(PATH[r], p); if (n > cells) cells = n }
                        extra = URL[r] > u
                        # In the PATH column of a row without a path, see print_row.
                        if (show_branch && BRANCH[r] > w && !(show_path && PATH[r] == "" && BRANCH[r] <= w + 1 + p)) {
                            # On the line of the URL if it fits there, else on a line of its own.
                            extra = (!extra && u + 1 + BRANCH[r] <= columns - 1) ? 1 : 2
                        }
                        total += WEIGHT[r] * (extra + cells)
                    }
                    if (best < 0 || total < best) { best = total; result = u " " w " " p " " k " " v }
                }
            }
            if (best < 0) result = min_url " " min_branch " " min_path " " min_package " " min_version
            print result
        }'
}

# The PACKAGE and VERSION columns: not in the list of repositories.
show_package_columns() {
    [[ $LIST_ONLY -eq 0 ]]
}

# The PUSHED column: with --show-pushed or --sort=pushed.
show_pushed_column() {
    [[ $SHOW_PUSHED -eq 1 ]]
}

# The CREATED column: with --show-created.
show_created_column() {
    [[ $SHOW_CREATED -eq 1 ]]
}

# True if a column right of column $1 is shown. Only then is a cell of
# column $1 padded: the last cell of a row is not.
# The columns from VERSION on, from left to right.
column_after_shown() {
    local column right=0
    for column in version pushed created first_commit first_author visibility; do
        if [[ $right -eq 1 ]]; then
            case "$column" in
                pushed) show_pushed_column && return 0 ;;
                created) show_created_column && return 0 ;;
                first_commit) show_first_commit_column && return 0 ;;
                first_author) show_first_author_column && return 0 ;;
                visibility) [[ $SHOW_VISIBILITY -eq 1 ]] && return 0 ;;
            esac
        elif [[ "$column" == "$1" ]]; then
            right=1
        fi
    done
    return 1
}

# The FIRST COMMIT column: with --show-first-commit-date.
show_first_commit_column() {
    [[ $SHOW_FIRST_COMMIT_DATE -eq 1 ]]
}

# The FIRST COMMIT column: its header is wider than a time.
FIRST_COMMIT_WIDTH=18

# The FIRST COMMIT BY column: with --show-first-author.
show_first_author_column() {
    [[ $SHOW_FIRST_AUTHOR -eq 1 ]]
}

# The widest author in the FIRST COMMIT BY column. A longer one is cut.
FIRST_AUTHOR_MAX_WIDTH=32
FIRST_AUTHOR_COLUMN_WIDTH=15

# Set FIRST_AUTHOR_COLUMN_WIDTH to the widest author of the shown rows, at
# least the header, at most FIRST_AUTHOR_MAX_WIDTH.
first_author_width() {
    local i width=15
    for i in "${!RESULT_STATUS[@]}"; do
        if row_shown "$i" && [[ ${#RESULT_FIRST_AUTHOR[$i]} -gt $width ]]; then
            width=${#RESULT_FIRST_AUTHOR[$i]}
        fi
    done
    if [[ $width -gt $FIRST_AUTHOR_MAX_WIDTH ]]; then
        width=$FIRST_AUTHOR_MAX_WIDTH
    fi
    FIRST_AUTHOR_COLUMN_WIDTH=$width
}

# The width of a time in the PUSHED and CREATED columns, see time_label.
TIME_WIDTH=16

# Set TIME_LABEL to the time $1 ("2026-10-22T18:53:33Z") as "2026-10-22 18:53".
# A variable, not output: no subshell for each row.
time_label() {
    TIME_LABEL="${1:0:10}"
    if [[ ${#1} -ge 16 ]]; then
        TIME_LABEL+=" ${1:11:5}"
    fi
}

# The BRANCH column: only with --branches.
show_branch_column() {
    [[ -n "$BRANCHES" ]]
}

# The PATH column shows where the file was found: with --alternativePaths, and
# with --type=node and nodeEngines, where a directory can have several files.
show_path_column() {
    [[ ( -n "$ALTERNATIVE_PATHS" || -n "$FILENAME_MATCH" || "$TYPE" == "node" || "$TYPE" == "nodeEngines" ) && $PATHS_HIDDEN -eq 0 ]]
}

# True if row $1 is printed: --hide-unknown and --hide-absent hide rows.
# The summary still counts the hidden rows.
row_shown() {
    case "${RESULT_STATUS[$1]}" in
        # Rows of a branch with a FILENAME MATCH, see filename_fallback.
        replaced) return 1 ;;
        no_file) [[ $HIDE_UNKNOWN -eq 0 ]] ;;
        not_in_file) [[ $HIDE_ABSENT -eq 0 ]] ;;
        *) return 0 ;;
    esac
}

# --hide-path: clear the path of the rows of each branch with only one
# shown dependency file. Without any path left, the PATH column goes.
hide_single_paths() {
    if [[ $HIDE_PATH -eq 0 ]]; then
        return 0
    fi
    local i
    # One awk for all rows: bash 3.2 has no associative arrays.
    # RESULT_STATUS is added last: after an interrupt, the other arrays can be longer.
    while IFS= read -r i; do
        RESULT_PATHS[i]=""
    done < <(for i in "${!RESULT_STATUS[@]}"; do
            # The path of a FILENAME MATCH is the match: it stays.
            if row_shown "$i" && [[ "${RESULT_STATUS[$i]}" != "filename_match" ]]; then
                printf '%s\t%s\t%s\t%s\n' "$i" "${RESULT_URLS[$i]}" "${RESULT_BRANCHES[$i]}" "${RESULT_PATHS[$i]}"
            fi
        done | awk -F '\t' '
            $4 != "" { row[NR] = $1; key[NR] = $2 "\t" $3; if (!seen[$2 "\t" $3 "\t" $4]++) paths[$2 "\t" $3]++ }
            END { for (n in row) if (paths[key[n]] == 1) print row[n] }')
    PATHS_HIDDEN=1
    for i in "${!RESULT_STATUS[@]}"; do
        if row_shown "$i" && [[ -n "${RESULT_PATHS[$i]}" ]]; then
            PATHS_HIDDEN=0
            break
        fi
    done
}

# Set BRANCH_LABEL to branch $1 with its status $2: "main *" for the default
# branch, "feat/x (+3/-2)" for 3 commits ahead and 2 behind, "feat/x (?)".
# A variable, not output: no subshell for each row.
branch_label() {
    case "$2" in
        "") BRANCH_LABEL="$1" ;;
        default) BRANCH_LABEL="$1 *" ;;
        "?") BRANCH_LABEL="$1 (?)" ;;
        *) BRANCH_LABEL="$1 (+${2%/*}/-${2#*/})" ;;
    esac
}

# Arguments: color, URL, branch, branch status (see branch_label), path, package, version,
# visibility, and optionally the color of the version, a mark for the end
# of the row, 1 for a conflict (a yellow "!" after the path), the note
# of row_note before the URL, the topics after it, the time of the
# PUSHED column (see time_label), the author of the first commit, and the
# times of the CREATED and FIRST COMMIT columns.
# A path, package or version that is too wide wraps and stays in its column.
# A URL never wraps: a line break makes it unclickable. A URL that is too
# wide gets its own line, and the other cells start on the next line.
# A branch does not wrap either: a branch that is too wide uses the empty
# PATH cell of its row, or gets a line of its own, from the branch column on,
# or further left if the line is too short.
print_row() {
    local row_color="$1" url="$2" branch="$3" branch_status="$4" path="$5" package="$6"
    local version="$7" visibility="$8" version_color_arg="${9:-}" mark="${10:-}" conflict="${11:-0}" note="${12:-}" topics="${13:-}" pushed="${14:-}" first_author="${15:-}" created="${16:-}" first_commit="${17:-}"
    # The URL has the color of the group, the other cells the color of their column.
    # The header (bold) and the dashes (no color) have one color for all cells.
    local branch_color="$COLOR_BRANCH" path_color="$COLOR_PATH" package_color="$COLOR_PACKAGE"
    local version_color="${version_color_arg:-$COLOR_VERSION}" visibility_color="$COLOR_VISIBILITY" time_color="" first_author_color=""
    if [[ -z "$row_color" || "$row_color" == "$BOLD" ]]; then
        branch_color="$row_color" path_color="$row_color" package_color="$row_color" version_color="$row_color" visibility_color="$row_color" time_color="$row_color" first_author_color="$row_color"
    fi
    # A cell after the URL: else the URL is not padded.
    local url_width=$URL_COLUMN_WIDTH
    if ! show_package_columns && ! show_branch_column && ! show_path_column && ! column_after_shown version; then
        url_width=0
    fi
    # Before the width checks: set_column_widths counts the label too.
    if [[ -n "$branch_status" ]]; then
        branch_label "$branch" "$branch_status"
        branch="$BRANCH_LABEL"
        if [[ "$branch_status" == "default" && -n "$row_color" && "$row_color" != "$BOLD" ]]; then
            branch_color="$COLOR_DEFAULT_BRANCH"
        fi
    fi

    # The note and the topics are part of the URL cell.
    local url_length=${#url}
    if [[ -n "$topics" ]]; then
        topics_label "$topics"
        url+="$TOPICS_LABEL"
    fi
    url="$note$url"
    local -a url_lines=("$url") branch_lines=() path_lines=() package_lines=() version_lines=()
    local line cell
    if [[ ${#url} -gt $URL_COLUMN_WIDTH ]]; then
        color_url_cell "$row_color" "$url" "${#note}" "$url_length" "$topics"
        printf "%s\n" "$URL_CELL"
        url_lines=("")
        # No cell follows the URL: the row is complete.
        if [[ $url_width -eq 0 ]]; then
            return 0
        fi
    fi
    # A branch that is too wide can use the PATH column of a row without a path.
    local spill=0
    if show_branch_column && show_path_column && [[ -z "$path" && ${#branch} -gt $BRANCH_COLUMN_WIDTH &&
        ${#branch} -le $((BRANCH_COLUMN_WIDTH + 1 + PATH_COLUMN_WIDTH)) ]]; then
        spill=1
    fi
    if [[ $spill -eq 1 ]]; then
        branch_lines=("$branch")
    elif show_branch_column && [[ ${#branch} -gt $BRANCH_COLUMN_WIDTH ]]; then
        # Keep the last column free, as in set_column_widths.
        local start=$((URL_COLUMN_WIDTH + 1)) latest=$((TERM_COLUMNS - 1 - ${#branch}))
        if [[ -n "${url_lines[0]}" && $start -le $latest ]]; then
            printf -v cell "%-*s" "$URL_COLUMN_WIDTH" "$url"
            color_url_cell "$row_color" "$cell" "${#note}" "$url_length" "$topics"
            printf "%s %s%s%s\n" "$URL_CELL" "$branch_color" "$branch" "$NC"
        else
            if [[ -n "${url_lines[0]}" ]]; then
                color_url_cell "$row_color" "$url" "${#note}" "$url_length" "$topics"
                printf "%s\n" "$URL_CELL"
            fi
            if [[ $start -gt $latest ]]; then
                start=$latest
            fi
            if [[ $start -lt 0 ]]; then
                start=0
            fi
            printf "%*s%s%s%s\n" "$start" "" "$branch_color" "$branch" "$NC"
        fi
        url_lines=("")
        branch_lines=("")
    elif show_branch_column; then
        branch_lines=("$branch")
    fi
    # Before the width checks: set_column_widths counts the "!" too.
    if [[ $conflict -eq 1 ]]; then
        path+="!"
    fi
    # A cell that fits needs no wrap: no subshell for most rows.
    if ! show_path_column; then
        :
    elif [[ ${#path} -le $PATH_COLUMN_WIDTH ]]; then
        path_lines=("$path")
    else
        while IFS= read -r line; do
            path_lines+=("$line")
        done < <(wrap_path "$PATH_COLUMN_WIDTH" "$path")
    fi
    if ! show_package_columns; then
        :
    elif [[ ${#package} -le $PACKAGE_COLUMN_WIDTH ]]; then
        package_lines=("$package")
    else
        while IFS= read -r line; do
            package_lines+=("$line")
        done < <(wrap_path "$PACKAGE_COLUMN_WIDTH" "$package")
    fi
    if ! show_package_columns; then
        :
    elif [[ ${#version} -le $VERSION_COLUMN_WIDTH ]]; then
        version_lines=("$version")
    else
        while IFS= read -r line; do
            version_lines+=("$line")
        done < <(wrap_text "$VERSION_COLUMN_WIDTH" "$version")
    fi

    local count=${#url_lines[@]}
    if show_branch_column && [[ ${#branch_lines[@]} -gt $count ]]; then
        count=${#branch_lines[@]}
    fi
    if show_path_column && [[ ${#path_lines[@]} -gt $count ]]; then
        count=${#path_lines[@]}
    fi
    if [[ ${#package_lines[@]} -gt $count ]]; then
        count=${#package_lines[@]}
    fi
    if [[ ${#version_lines[@]} -gt $count ]]; then
        count=${#version_lines[@]}
    fi

    # Pad first, then color: the color codes have no width.
    local i row
    for ((i = 0; i < count; i++)); do
        printf -v cell "%-*s" "$url_width" "${url_lines[$i]:-}"
        # Only the first line has the URL, and so the note and the topics. Not
        # if the URL got a line of its own.
        if [[ $i -eq 0 && -n "${url_lines[0]}" ]]; then
            color_url_cell "$row_color" "$cell" "${#note}" "$url_length" "$topics"
        else
            color_url_cell "$row_color" "$cell" 0
        fi
        row="$URL_CELL"
        if [[ $spill -eq 1 && $i -eq 0 ]]; then
            printf -v cell "%-*s" "$((BRANCH_COLUMN_WIDTH + 1 + PATH_COLUMN_WIDTH))" "${branch_lines[$i]:-}"
            row+=" $branch_color$cell$NC"
        elif show_branch_column; then
            printf -v cell "%-*s" "$BRANCH_COLUMN_WIDTH" "${branch_lines[$i]:-}"
            row+=" $branch_color$cell$NC"
        fi
        if show_path_column && ! [[ $spill -eq 1 && $i -eq 0 ]]; then
            printf -v cell "%-*s" "$PATH_COLUMN_WIDTH" "${path_lines[$i]:-}"
            # Pad first, then color the "!": the color codes have no width.
            if [[ $conflict -eq 1 && "${path_lines[$i]:-}" == *"!" && $((i + 1)) -eq ${#path_lines[@]} ]]; then
                local text="${path_lines[$i]%!}"
                cell="$text$YELLOW!$NC$path_color${cell:$((${#text} + 1))}"
            fi
            row+=" $path_color$cell$NC"
        fi
        if show_package_columns; then
            # Color the text only: an underline must not run over the padding.
            local package_text="${package_lines[$i]:-}"
            printf -v cell "%-*s" "$PACKAGE_COLUMN_WIDTH" ""
            row+=" $package_color$package_text$NC${cell:${#package_text}}"
            # The last cell is not padded.
            if column_after_shown version; then
                printf -v cell "%-*s" "$VERSION_COLUMN_WIDTH" "${version_lines[$i]:-}"
                row+=" $version_color$cell$NC"
            else
                row+=" $version_color${version_lines[$i]:-}$NC"
            fi
        fi
        if [[ $i -eq 0 ]] && show_pushed_column; then
            cell="$pushed"
            if column_after_shown pushed; then
                printf -v cell "%-*s" "$TIME_WIDTH" "$pushed"
            fi
            row+=" $time_color$cell$NC"
        fi
        if [[ $i -eq 0 ]] && show_created_column; then
            cell="$created"
            if column_after_shown created; then
                printf -v cell "%-*s" "$TIME_WIDTH" "$created"
            fi
            row+=" $time_color$cell$NC"
        fi
        if [[ $i -eq 0 ]] && show_first_commit_column; then
            cell="$first_commit"
            if column_after_shown first_commit; then
                printf -v cell "%-*s" "$FIRST_COMMIT_WIDTH" "$first_commit"
            fi
            row+=" $time_color$cell$NC"
        fi
        if [[ $i -eq 0 ]] && show_first_author_column; then
            cell="$first_author"
            # Cut the name, not the " [fork]".
            if [[ ${#cell} -gt $FIRST_AUTHOR_COLUMN_WIDTH ]]; then
                local fork_mark=""
                if [[ "$cell" == *" [fork]" ]]; then
                    fork_mark=" [fork]"
                    cell="${cell% \[fork\]}"
                fi
                cell="${cell:0:$((FIRST_AUTHOR_COLUMN_WIDTH - ${#fork_mark} - 1))}…$fork_mark"
            fi
            # Pad by characters, not with printf: printf counts the bytes of "ü".
            if column_after_shown first_author; then
                local first_author_text="$cell"
                printf -v cell "%-*s" "$FIRST_AUTHOR_COLUMN_WIDTH" ""
                cell="$first_author_text${cell:${#first_author_text}}"
            fi
            row+=" $first_author_color$cell$NC"
        fi
        if [[ $i -eq 0 && $SHOW_VISIBILITY -eq 1 ]]; then
            row+=" $visibility_color$visibility$NC"
        fi
        if [[ $i -eq 0 && -n "${mark:-}" ]]; then
            # "*": affected, "?": not checked (no version range).
            if [[ "$mark" == "?" ]]; then
                row+=" $YELLOW$mark$NC"
            else
                row+=" $COLOR_AFFECTED$mark$NC"
            fi
        fi
        printf "%s\n" "$row"
    done
}

# Set ORDERED_ROWS to the entries of the table, "<row>:<topic>", in its
# order: by group (the groups of archived repositories last), then by the
# field of --sort (a time newest first, a text A to Z, an unknown value
# last), then by URL, branch, path and package. With --group=topic, a row
# has an entry for each topic that matches --topics, else one with "-".
ordered_rows() {
    # Sort the rows by URL, branch, path and package. The index is the last field.
    # The default branch first: "0" before its name, "1" before the others.
    # With a --sort field, its value first, then a tab: an author can have spaces.
    local sorted_rows key
    # RESULT_STATUS is added last: after an interrupt, the other arrays can be longer.
    # A case pattern in $(...) starts with "(": bash 3.2 (macOS) fails without it.
    sorted_rows=$(for i in "${!RESULT_STATUS[@]}"; do
        first=1
        if [[ "${RESULT_BRANCH_STATUS[$i]}" == "default" ]]; then
            first=0
        fi
        case "$SORT" in
            (pushed) key="${RESULT_PUSHED[$i]}" ;;
            (created) key="${RESULT_CREATED[$i]}" ;;
            (first-commit-date) key="${RESULT_FIRST_COMMIT_DATE[$i]}" ;;
            (first-author) key="${RESULT_FIRST_AUTHOR[$i]}" ;;
            (visibility) key="${RESULT_VISIBILITY[$i]}" ;;
        esac
        # An unknown value ("?") goes last. A time sorts in reverse: "0". A
        # text gets "0" before it, and an unknown one "1".
        case "$SORT" in
            (name) ;;
            (pushed | created | first-commit-date)
                if [[ -z "$key" || "$key" == "?" ]]; then
                    key=0
                fi
                printf '%s\t' "$key"
                ;;
            (*)
                if [[ -z "$key" || "$key" == "?" ]]; then
                    key=1
                else
                    key="0$key"
                fi
                printf '%s\t' "$key"
                ;;
        esac
        echo "${RESULT_URLS[$i]} $first${RESULT_BRANCHES[$i]} ${RESULT_PATHS[$i]} ${RESULT_PACKAGES[$i]} $i"
    done | case "$SORT" in
        (name) sort --ignore-case ;;
        (pushed | created | first-commit-date) sort --field-separator=$'\t' --key=1,1r --key=2f ;;
        (*) sort --field-separator=$'\t' --key=1,1f --key=2f ;;
    esac | awk '{ print $NF }')

    # Group the rows: one line per entry with the keys of its group, then one
    # sort. The position in sorted_rows keeps the order of --sort in a group.
    # A level that --group leaves out has the key 0 for all rows.
    # A string, not an array: an empty array fails with nounset in bash 3.2 (macOS).
    local i pos=0 archived fork rank topic topics
    ORDERED_ROWS=$(for i in $sorted_rows; do
        pos=$((pos + 1))
        if ! row_shown "$i"; then
            continue
        fi
        archived=0 fork=0 rank=0
        if [[ $GROUP_ARCHIVED -eq 1 ]]; then
            archived=${RESULT_ARCHIVED[$i]}
        fi
        if [[ $GROUP_FORK -eq 1 ]]; then
            fork=${RESULT_FORK[$i]}
        fi
        if [[ $GROUP_RESULT -eq 1 ]]; then
            case "${RESULT_STATUS[$i]}" in
                (found | affected) rank=1 ;;
                (unchecked) rank=2 ;;
                (not_affected) rank=3 ;;
                (filename_match) rank=4 ;;
                (not_in_file) rank=5 ;;
                (no_file) rank=6 ;;
                (error) rank=7 ;;
                (*) rank=8 ;;
            esac
            # FOUND has all rows with a version, affected by --affected or not.
            if [[ $GROUP_BY_AFFECTED -eq 0 && $rank -le 3 ]]; then
                rank=1
            fi
        fi
        topics=""
        if [[ $GROUP_TOPIC -eq 1 ]]; then
            for topic in ${RESULT_TOPICS[$i]}; do
                if [[ -z "$TOPICS_FILTER" || "$topic" =~ $TOPICS_FILTER ]]; then
                    topics+=" $topic"
                fi
            done
        fi
        # "-": no topic. Its group is after those of the topics: key 1.
        for topic in ${topics:--}; do
            if [[ "$topic" == "-" ]]; then
                printf '%s\t%s\t1\t%s\t%s\t%s:-\n' "$archived" "$fork" "$rank" "$pos" "$i"
            else
                printf '%s\t%s\t0%s\t%s\t%s\t%s:%s\n' "$archived" "$fork" "$topic" "$rank" "$pos" "$i" "$topic"
            fi
        done
    done | LC_ALL=C sort --field-separator=$'\t' --key=1,1 --key=2,2 --key=3,3 --key=4,4 --key=5,5n | awk '{ print $NF }')
}

# Set the texts of row_group that are the same for all rows, in the style $1:
# "table" (upper case) or "md" (Markdown).
row_groups_init() {
    ROW_GROUP_STYLE="$1"
    ROW_GROUP_FILES=$(dep_file_names)
    ROW_GROUP_FILES="${ROW_GROUP_FILES// /, }"
    ROW_GROUP_FILENAME_MATCH="$FILENAME_MATCH"
    if [[ "$1" == "md" ]]; then
        ROW_GROUP_FILENAME_MATCH=$(markdown_cell "$FILENAME_MATCH")
    fi
}

# Set ROW_GROUP to the heading of the group of the entry $1 of ORDERED_ROWS,
# e.g. "ARCHIVED FORKS, TOPIC typo3: FOUND", in the style of row_groups_init.
row_group() {
    local i="${1%%:*}" topic="${1#*:}" status label label_md prefix="" prefix_md=""
    status="${RESULT_STATUS[$i]}"
    # Without the level result, one group: RESULTS (REPOSITORIES in the list).
    case "$status" in
        listed) label="REPOSITORIES" label_md="Repositories" ;;
        *) label="RESULTS" label_md="Results" ;;
    esac
    if [[ $GROUP_RESULT -eq 1 ]]; then
        case "$status" in
            affected | not_affected | unchecked | found) label="FOUND" label_md="Found" ;;
            filename_match) label="FILENAME MATCH ($FILENAME_MATCH)" label_md="File name match ($ROW_GROUP_FILENAME_MATCH)" ;;
            not_in_file) label="PACKAGE NOT FOUND" label_md="Package not found" ;;
            no_file) label="VERSION FILE NOT FOUND ($ROW_GROUP_FILES)" label_md="Version file not found ($ROW_GROUP_FILES)" ;;
            listed) ;;
            *) label="PARSE ERROR" label_md="Parse error" ;;
        esac
    fi
    if [[ $GROUP_BY_AFFECTED -eq 1 ]]; then
        case "$status" in
            affected) label="AFFECTED" label_md="Affected" ;;
            unchecked) label="NOT CHECKED (no version range)" label_md="Not checked (no version range)" ;;
            not_affected) label="NOT AFFECTED" label_md="Not affected" ;;
        esac
    fi
    # The levels before the result, e.g. "ARCHIVED FORKS, TOPIC typo3".
    if [[ $GROUP_ARCHIVED -eq 1 && ${RESULT_ARCHIVED[$i]} -eq 1 ]]; then
        prefix="ARCHIVED" prefix_md="Archived"
    fi
    if [[ $GROUP_FORK -eq 1 && ${RESULT_FORK[$i]} -eq 1 ]]; then
        prefix="${prefix:+$prefix }FORKS"
        prefix_md="${prefix_md:+$prefix_md forks}"
        prefix_md="${prefix_md:-Forks}"
    fi
    if [[ $GROUP_TOPIC -eq 1 && "$topic" == "-" ]]; then
        prefix="${prefix:+$prefix, }NO TOPICS"
        prefix_md="${prefix_md:+$prefix_md, no topics}"
        prefix_md="${prefix_md:-No topics}"
    elif [[ $GROUP_TOPIC -eq 1 ]]; then
        prefix="${prefix:+$prefix, }TOPIC $topic"
        prefix_md="${prefix_md:+$prefix_md, topic $topic}"
        prefix_md="${prefix_md:-Topic $topic}"
    fi
    if [[ "$ROW_GROUP_STYLE" == "md" ]]; then
        label="$label_md" prefix="$prefix_md"
    fi
    ROW_GROUP="$label"
    if [[ -n "$prefix" && "$status" == "listed" ]]; then
        ROW_GROUP="$prefix"
    elif [[ -n "$prefix" ]]; then
        ROW_GROUP="$prefix: $label"
    fi
}

# Print a line of "=" over the full width.
print_divider() {
    local line
    printf -v line '%*s' "$TERM_COLUMNS" ""
    printf '%s\n' "${line// /=}"
}

print_results() {
    # The terminal can change its size during a long scan. After Ctrl-C, stdin
    # can be a pipe of the scan loop: tput then finds no terminal.
    if [[ $REPORT_ONLY -eq 0 ]]; then
        TERM_COLUMNS=$(tput cols 2>/dev/null </dev/tty || echo "$TERM_COLUMNS")
    fi
    local dep_file_name
    dep_file_name=$(dep_file_names)
    dep_file_name="${dep_file_name// / or }"

    echo ""
    if [[ $LIST_ONLY -eq 1 ]]; then
        printf '%s\n' "${BOLD}Repositories of $OWNER${NC}"
    else
        printf '%s\n' "${BOLD}Results: ${NC}$(packages_label)${BOLD} in repositories${NC}${AFFECTED:+ (affected: ${COLOR_VERSION}$AFFECTED${NC})}"
    fi
    print_divider
    echo ""

    # Print header
    hide_single_paths
    set_column_widths
    print_row "$BOLD" "REPO URL" "BRANCH" "" "PATH" "PACKAGE" "VERSION" "VISIBILITY" "" "" "" "" "" "PUSHED (UTC)" "FIRST COMMIT BY" "CREATED (UTC)" "FIRST COMMIT (UTC)"
    print_row "" "--------" "------" "" "----" "-------" "-------" "----------" "" "" "" "" "" "------------" "---------------" "-------------" "------------------"

    local has_results=0

    ordered_rows
    row_groups_init table
    local entry i group=""
    for entry in $ORDERED_ROWS; do
        i="${entry%%:*}"
        local status="${RESULT_STATUS[$i]}"
        local url="${RESULT_URLS[$i]}"
        if [[ ${RESULT_FORK[$i]} -eq 1 ]]; then
            url+="$FORK_MARK"
        fi
        local version="${RESULT_VERSIONS[$i]}"
        local visibility="${RESULT_VISIBILITY[$i]}"
        local path="${RESULT_PATHS[$i]}"
        local branch="${RESULT_BRANCHES[$i]}"
        local branch_status="${RESULT_BRANCH_STATUS[$i]}"
        local conflict="${RESULT_CONFLICT[$i]}"
        local package="${RESULT_PACKAGES[$i]}"
        local topics="${RESULT_TOPICS[$i]}"
        time_label "${RESULT_PUSHED[$i]}"
        local pushed="$TIME_LABEL"
        local first_author="${RESULT_FIRST_AUTHOR[$i]}"
        time_label "${RESULT_CREATED[$i]}"
        local created="$TIME_LABEL"
        time_label "${RESULT_FIRST_COMMIT_DATE[$i]}"
        local first_commit="$TIME_LABEL"

        row_group "$entry"
        if [[ "$ROW_GROUP" != "$group" ]]; then
            group="$ROW_GROUP"
            echo ""
            printf '%s\n' "${BOLD}$group${NC}"
        fi

        # With --affected, the color of the version and a "*" at the end show
        # whether it is affected. Not affected rows do not count as results.
        if [[ "$status" == "affected" ]]; then
            print_row "$GREEN" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "$COLOR_AFFECTED" "*" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "not_affected" ]]; then
            print_row "$GREEN" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "$COLOR_NOT_AFFECTED" "" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
        elif [[ "$status" == "unchecked" ]]; then
            print_row "$GREEN" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "?" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "found" ]]; then
            print_row "$GREEN" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "no_file" || "$status" == "error" ]]; then
            row_note "$i"
            print_row "$YELLOW" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "" "$conflict" "$ROW_NOTE" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "filename_match" ]]; then
            print_row "$BLUE" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "not_in_file" ]]; then
            row_note "$i"
            print_row "$CYAN" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "" "$conflict" "$ROW_NOTE" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        elif [[ "$status" == "listed" ]]; then
            print_row "$NC" "$url" "$branch" "$branch_status" "$path" "$package" "$version" "$visibility" "" "" "$conflict" "" "$topics" "$pushed" "$first_author" "$created" "$first_commit"
            has_results=1
        fi
    done

    if [[ ${#RESULT_STATUS[@]} -eq 0 && $SCAN_INTERRUPTED -eq 1 ]]; then
        printf '%s\n' "${YELLOW}No results yet.${NC}"
    elif [[ $LIST_ONLY -eq 0 && -z "$PACKAGES" && $FILENAME_MATCH_COUNT -eq 0 ]]; then
        printf '%s\n' "${YELLOW}No file matches --filename-match '$FILENAME_MATCH'.${NC}"
    elif [[ ${#RESULT_STATUS[@]} -eq 0 && $MERGED_COUNT -gt 0 ]]; then
        printf '%s\n' "${YELLOW}All matching branches are merged (hidden by --hide-merged).${NC}"
    elif [[ ${#RESULT_STATUS[@]} -eq 0 ]]; then
        printf '%s\n' "${YELLOW}No branch matches --branches '$BRANCHES'.${NC}"
    elif [[ $has_results -eq 0 ]]; then
        printf '%s\n' "${GREEN}No found package is affected.${NC}"
    fi

    # Summary
    echo ""
    print_divider
    printf '%s\n' "${BOLD}Summary:${NC}"
    if [[ $SCAN_INTERRUPTED -eq 1 ]]; then
        echo "  - Total repos scanned: $((SCAN_POSITION - 1)) of $TOTAL_REPOS (stopped in repo $SCAN_POSITION)"
    elif [[ $LIST_ONLY -eq 1 ]]; then
        echo "  - Repos listed: $TOTAL_REPOS"
    else
        echo "  - Total repos scanned: $TOTAL_REPOS"
    fi
    if [[ -n "$REPO_FILTER" ]]; then
        echo "  - Repos not matching --repo: $FILTERED_OUT_COUNT"
    fi
    if [[ -n "$TOPICS_FILTER" ]]; then
        echo "  - Repos without a topic matching --topics: $TOPICS_FILTERED_OUT_COUNT"
    fi
    if [[ -n "$BRANCHES" ]]; then
        echo "  - Branches scanned: $BRANCHES_SCANNED"
        echo "  - Repos without a matching branch: $NO_BRANCH_COUNT"
        if [[ $HIDE_MERGED -eq 1 ]]; then
            echo "  - Merged branches: hidden ($MERGED_COUNT)"
        else
            echo "  - Merged branches: shown (hide them with --hide-merged)"
        fi
    fi
    if [[ -n "$ARCHIVED_COUNT" && "$ARCHIVED" == "hide" ]]; then
        echo "  - Archived repos: $ARCHIVED_COUNT (skipped, see --archived)"
    elif [[ -n "$ARCHIVED_COUNT" ]]; then
        echo "  - Archived repos: $ARCHIVED_COUNT"
    fi
    if [[ "$ARCHIVED" == "only" && "$OWNER_TYPE" != "repo" ]]; then
        echo "  - Repos not archived: $NOT_ARCHIVED_COUNT (skipped)"
    fi
    # Without forks and without --forks: no line.
    if [[ -n "$FORK_COUNT" && "$FORKS" == "hide" ]]; then
        echo "  - Forks: $FORK_COUNT (skipped, see --forks)"
    elif [[ -n "$FORK_COUNT" && ( "$FORK_COUNT" -gt 0 || "$FORKS" != "show" ) ]]; then
        echo "  - Forks: $FORK_COUNT"
    fi
    if [[ "$FORKS" == "only" && "$OWNER_TYPE" != "repo" ]]; then
        echo "  - Repos not forks: $NOT_FORK_COUNT (skipped)"
    fi
    if [[ $OFFLINE -eq 1 ]]; then
        echo "  - Cache: offline (pushes are not checked)"
    else
        echo "  - Cache: $REFRESHED_COUNT repos with new pushes refreshed"
    fi
    # With --branches, the counts are per branch.
    local rows="Repos"
    if [[ -n "$BRANCHES" ]]; then
        rows="Branches"
    fi
    if [[ -n "$FILENAME_MATCH" ]]; then
        printf '%s\n' "  - $rows without a version, with a file name match: ${BLUE}$FILENAME_MATCH_COUNT${NC}"
    fi
    # Without --packages: only the file names were checked.
    if [[ -z "$PACKAGES" ]]; then
        :
    # A file can give several rows: count packages, not repositories.
    elif [[ -n "$AFFECTED" ]]; then
        printf '%s\n' "  - Packages affected: ${RED}$AFFECTED_COUNT${NC}"
        if [[ $UNCHECKED_COUNT -gt 0 ]]; then
            printf '%s\n' "  - Versions without a version range, not checked (\"?\"): ${YELLOW}$UNCHECKED_COUNT${NC}"
        fi
    else
        printf '%s\n' "  - Packages found: ${GREEN}$FOUND_COUNT${NC}"
    fi
    local unknown_note="" absent_note=""
    if [[ $HIDE_UNKNOWN -eq 1 ]]; then
        unknown_note=" (hidden)"
    fi
    if [[ $HIDE_ABSENT -eq 1 ]]; then
        absent_note=" (hidden)"
    fi
    if [[ -n "$PACKAGES" ]]; then
        printf '%s\n' "  - $rows without $dep_file_name: ${YELLOW}$NO_FILE_COUNT${NC}$unknown_note"
    fi
    if [[ $PARSE_ERROR_COUNT -gt 0 ]]; then
        printf '%s\n' "  - Dependency files that are not valid JSON: ${YELLOW}$PARSE_ERROR_COUNT${NC}"
    fi
    if [[ $NODE_VERSION_CONFLICT_COUNT -gt 0 ]]; then
        printf '%s\n' "  - package.json with a .nvmrc or .node-version outside its \"engines\": ${YELLOW}$NODE_VERSION_CONFLICT_COUNT${NC}"
    fi
    if [[ $LOCK_CONFLICT_COUNT -gt 0 ]]; then
        printf '%s\n' "  - Directories with package-lock.json and yarn.lock: ${YELLOW}$LOCK_CONFLICT_COUNT${NC}"
    fi
    if [[ -n "$PACKAGES" ]]; then
        printf '%s\n' "  - Files without $(packages_label): ${CYAN}$NOT_FOUND_COUNT${NC}$absent_note"
    fi

    local requests cache_hits oldest
    read -r requests cache_hits oldest <<< "$(awk '
        { requests++ }
        $1 == "cache" { hits++; if (oldest == "" || $2 < oldest) oldest = $2 }
        END { print requests + 0, hits + 0, oldest }
    ' "$REQUEST_LOG")"
    if [[ $cache_hits -gt 0 ]]; then
        echo "  - Requests served from the cache: $cache_hits of $requests (oldest entry: $(format_age $(($(date +%s) - oldest))) old)"
    else
        echo "  - Requests served from the cache: 0 of $requests"
    fi
    local complete="complete"
    if [[ $SCAN_INTERRUPTED -eq 1 ]]; then
        complete="NOT complete"
    fi
    [[ $REPORT_ONLY -eq 1 ]] || log INFO "Done ($complete): ${#RESULT_STATUS[@]} rows, $AFFECTED_COUNT affected, $FOUND_COUNT found, $NO_FILE_COUNT without file, $PARSE_ERROR_COUNT parse errors, $NOT_FOUND_COUNT without package; $cache_hits of $requests requests from the cache"
    if [[ $SCAN_INTERRUPTED -eq 1 ]]; then
        echo ""
        printf '%s\n' "${RED}${BOLD}Scanning NOT complete.${NC}"
    fi
    echo ""
}
