# GitHub Dependency Scanner

A bash script that scans all repositories in a GitHub organization or personal account (or a single repository) to find which repos use packages in an affected version range.

## Why?

Managing dependencies across dozens (or hundreds) of repositories is challenging:

- **Upgrade planning**: Before a major version bump, know exactly which repos need updating
- **Security audits**: Quickly find repos using a vulnerable package version
- **Dependency tracking**: Get a unified view of package versions across all your projects

GitHub's built-in tools (Dependency Graph, Dependabot) work per-repository, but don't provide a simple way to query "which repos use package X below version Y" across your entire organization.

This script fills that gap.

## Features

- Scans all repositories in a GitHub organization or personal account (archived repositories only with `--archived`)
- Supports **Composer** (PHP) and **Node** (JavaScript) dependencies
- Reads the installed Composer version from `composer.lock` (or the constraint from `composer.json` with `--type=composerJson`)
- Reads the installed Node version from `package-lock.json` or `yarn.lock` (or the constraint from `package.json` with `--type=nodeJson`)
- Reads the Node versions of a project (`engines` in `package.json`, `.nvmrc`, `.node-version`) with `--type=nodeEngines`
- Rate limiting to avoid GitHub API limits
- Caches every GitHub request in `./var/cache`, so a second scan needs no network
- Colored output with progress indicator
- Shows repo visibility (public/private) with `--show-visibility`
- Handles missing dependency files gracefully

## Requirements

- **[GitHub CLI (gh)](https://cli.github.com/)** - must be installed and authenticated
- **[jq](https://jqlang.github.io/jq/)** - JSON parser

The script needs its `lib/` directory next to it. A symlink to the script works.

### Installation

```bash
# macOS
brew install gh jq

# Authenticate GitHub CLI
gh auth login
```

## Usage

### CLI Flags

```bash
./gh-dep-scanner.sh [OPTIONS]

Options (values only in the form --option=value):
  --url=<url>         GitHub URL (org or personal repos page, or one repo)
  --type=<type>       Dependency type: "composer" (composer.lock), "composerJson"
                      (composer.json), "node" (package-lock.json or yarn.lock),
                      "nodeJson" (package.json) or "nodeEngines" ("engines" in
                      package.json, .nvmrc, .node-version)
  --packages[=regex]  Packages whose name matches this extended regular
                      expression, e.g. '^livewire/livewire$'; without a regex,
                      all packages
  --affected=<ranges> Optional: affected version ranges, as in security
                      advisories, e.g. '>=13.0.0,<13.3.5|<6.4.5' (default:
                      show all found packages)
  --alternativePaths[=regex]
                      Optional: also check the directories that match this
                      extended regular expression (one row per dependency
                      file); without a regex, all directories
  --archived[=mode]   Optional: "hide" (default), "show" (in groups of their
                      own, e.g. "ARCHIVED: FOUND") or "only" the archived
                      repos; without a mode: show
  --branch=<name>     Optional: specific branch to check (default: repo's default)
  --branches[=regex]  Optional: check all branches that match this extended
                      regular expression (instead of one branch); without a
                      regex, all branches. After the branch: "*" for the
                      default branch, else "(+3/-2)": 3 commits ahead of the
                      default branch, 2 behind
  --cache-repo-list-max-age=<minutes>
                      Optional: use the cached repository list without a check
                      for changes (3 requests) if the last check is younger
                      than this (default: 30; 0: always check)
  --delay=<seconds>   Optional: delay after each network request (default: 0);
                      requests served from the cache do not wait. Without it,
                      the scan slows down when less than 20 % of the rate
                      limit is left, and waits for the reset when it is used up
  --excludePaths=<regex>
                      Optional, with --alternativePaths: do not check the
                      directories that match this extended regular
                      expression, e.g. --excludePaths=node_modules (default
                      with --type=nodeEngines: node_modules/, bower_components/,
                      jspm_packages/, web_modules/, vendor/, .yarn/,
                      .pnpm-store/)
  --filename-match=<regex>
                      Optional: a fallback for a repository without a version
                      in any scanned branch: if a file path matches this
                      extended regular expression, one row in FILENAME MATCH
                      replaces the rows of a branch; works without
                      --packages too, e.g. --filename-match='(^|/)wp-content/'
  --forks=<mode>      Optional: "hide", "show" (default) or "only" the forks;
                      a fork has "[fork]" after its URL
  --group=<levels>    Optional: groups of the rows, a list of "archived"
                      (archived repos last, in groups of their own), "fork"
                      (forks likewise, e.g. "FORKS: FOUND"), "topic" (a group
                      per topic, with a --topics regex per matching topic,
                      e.g. "TOPIC typo3: FOUND"; implies --topics),
                      "result" (FOUND, PACKAGE NOT FOUND, ...) and "affected"
                      (with result and --affected: split FOUND into AFFECTED,
                      NOT CHECKED ("?") and NOT AFFECTED); "none": one group.
                      Default: archived,result
  --hide-absent       Optional: hide rows without a matching package, and
                      those of --hide-unknown
  --hide-merged       Optional, with --branches: hide branches that are fully
                      merged into the default branch (ahead 0; squash and
                      rebase merges are not detected)
  --hide-path         Optional: hide the path of a branch with only one found
                      dependency file
  --hide-unknown      Optional: hide rows without a dependency file
  --no-cache          Optional: do not read the cache in ./var/cache (new
                      responses are still written to it)
  --offline           Optional: use the cached repository list and do not check
                      for pushes (a cached scan then needs no network)
  --output-text[=file], --output-md[=file], --output-html[=file], --output-pdf[=file]
                      Optional: also write the results to a file, 160 columns
                      wide: plain text, Markdown tables, HTML (white page with
                      the colors) or PDF (that HTML, printed by a headless
                      Chromium or Google Chrome; CHROMIUM=<path> for another).
                      A relative path is below ./output. Without a file:
                      <owner>_<packages>, e.g. dmind-gmbh_typo3-cms-core.pdf.
                      An existing file stays: the new one gets -1, -2, ...
  --repo=<regex>      Optional: only repos whose name matches this extended
                      regular expression, e.g. --repo='^typo3-'
  --show-created      Optional: add a column with the creation of the repo on
                      GitHub (for an imported repo: the import, for a fork:
                      the fork)
  --show-first-author Optional: add a column with the author of the first
                      commit of the default branch (GitHub does not store who
                      created a repo). A fork shows "[fork]"
  --show-first-commit-date
                      Optional: add a column with the time of the first
                      commit of the default branch
  --show-pushed       Optional: add a column with the last push to any branch
  --show-visibility   Optional: add a column with the repo visibility
  --sort=<order>      Optional: order of the rows in each group: "name"
                      (default), "pushed", "created", "first-commit-date"
                      (newest first), "first-author" or "visibility" (A to
                      Z). A field adds its column, as its --show-* option.
                      Without --packages and --filename-match, only the
                      repos are listed
  --topics[=regex]    Optional: show all topics of a repo after its URL; with
                      a regex, only repos with a topic that matches this
                      extended regular expression (matching topics in bold)
  -h, --help          Show help message
  -v, --verbose       Print each command before it runs (set -x)
```

## Examples

### Find repos with Livewire < 4 in an organization

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^livewire/livewire$' \
  --affected='<4'
```

### Find repos with React < 18 for a personal account

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/USERNAME" \
  --type=node \
  --packages='^react$' \
  --affected='<18'
```

### Find repos with Laravel < 10 on develop branch

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/MyOrg/repositories" \
  --type=composer \
  --packages='^laravel/framework$' \
  --affected='<10' \
  --branch=develop
```

### Find all repos that use Livewire, in any version

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^livewire/livewire$'
```

### Check all branches that match a regular expression

`--branches` takes an extended regular expression. Each matching branch is one row, linked to the branch. Repositories without a matching branch are only counted in the summary.

```bash
# Branches that start with feat/ or upgrade/
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^typo3/cms-core$' \
  --affected='<13' \
  --branches='^feat/|^upgrade/'

# Branches that contain "typo3", or end with "upgrade"
./gh-dep-scanner.sh ... --branches='typo3'
./gh-dep-scanner.sh ... --branches='upgrade$'

# All branches
./gh-dep-scanner.sh ... --branches
```

### Debug a scan

`--verbose` prints each command before it runs.

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^livewire/livewire$' \
  --affected='<4' \
  --verbose
```

### Check a single repository

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/OWNER/REPO" \
  --type=composer \
  --packages='^laravel/framework$' \
  --affected='<10'
```

### Check the constraint in composer.json instead of the installed version

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composerJson \
  --packages='^livewire/livewire$' \
  --affected='<4'
```

### Also check subdirectories

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^typo3/cms-core$' \
  --affected='<12' \
  --alternativePaths='^(app|packages/[^/]+)$'
```

### Check the constraint in package.json instead of the installed version

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/USERNAME" \
  --type=nodeJson \
  --packages='^react$' \
  --affected='<18'
```

### Find projects that still allow Node < 20

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=nodeEngines \
  --packages='^node$' \
  --affected='<20' \
  --alternativePaths
```

### Find WordPress projects

Without `--packages`, only the file names are checked:

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --filename-match='(^|/)wp-content/'
```

### List the repositories by their last push

Without `--packages`, no file is fetched:

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --sort=pushed
```

### Show the visibility of each repository

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^livewire/livewire$' \
  --show-visibility
```

### Show the author of the first commit of each repository

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --show-first-author
```

### Fetch everything again

`--no-cache` ignores the cache and replaces its entries with new responses.

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^livewire/livewire$' \
  --no-cache
```

## Cache

Each GitHub request is cached in `./var/cache` (relative to the current directory):

```
var/cache/
    api/orgs/YOUR_ORG/repos                     gh api --paginate orgs/YOUR_ORG/repos?type=all
    api/orgs/YOUR_ORG/repos.pushed              the newest pushes (also .updated, .full)
    api/orgs/NAME?about                         gh api orgs/NAME
    repo-view/OWNER/REPO                        gh repo view OWNER/REPO
    api/repos/OWNER/REPO/
        branches/main                           the commit of branch main
        branches?compare=main&heads             all branches with their commits and ahead/behind (for --branches)
        commit/<sha>/composer.lock              the file in commit <sha>
        commit/<sha>/tree?recursive=1           the file list (for --alternativePaths)
        commit/<sha>/webroot/composer.lock      a file in a subdirectory
```

- Files are cached by commit. A commit does not change, so these entries do not get old.
- A file that does not exist is cached too, with the suffix `.404`.
- Other errors (rate limit, authentication, network) are not cached.
- Each scan updates the repository list (a full list once in 24 hours, else only the repositories with new pushes) and deletes the entries of a repository that are older than its last push, except the files by commit. A list checked less than 30 minutes ago is used without a check (`--cache-repo-list-max-age`). With `--offline`, a cached scan uses only local data.
- To fetch some requests again, delete their entries, for example:
  - `rm -r var/cache/api/repos/OWNER/REPO/branches` to check the branches again
  - `rm -r var/cache/api/repos/OWNER/REPO` to scan one repository again
- To fetch everything again, use `--no-cache` or delete `var/cache`.

Each run logs its GitHub requests and its steps to `./var/log/gh-dep-scanner.log`. At startup, a log of 20 MB or more is cut to its newer half.

## Sample Output

```bash
./gh-dep-scanner.sh \
  --url="https://github.com/orgs/YOUR_ORG/repositories" \
  --type=composer \
  --packages='^typo3/cms-core$' \
  --affected='<13' \
  --group=archived,result,affected \
  --topics
```

```
Scanning YOUR_ORG repositories for packages matching ^typo3/cms-core$, affected: <13...
Branch: default

Results: packages matching ^typo3/cms-core$ in repositories (affected: <13)
==========================================================================================

REPO URL                                                    PACKAGE        VERSION
--------                                                    -------        -------

AFFECTED
https://github.com/YOUR_ORG/client-portal [typo3, intranet] typo3/cms-core v12.4.45 *
https://github.com/YOUR_ORG/shop-backend [typo3, shop]      typo3/cms-core v11.5.41 *

NOT AFFECTED
https://github.com/YOUR_ORG/project-alpha [typo3]           typo3/cms-core v13.4.36

PACKAGE NOT FOUND
https://github.com/YOUR_ORG/time-tracker                                   Not found

VERSION FILE NOT FOUND (composer.lock)
https://github.com/YOUR_ORG/marketing-site                                 N/A

==========================================================================================
Summary:
  - Total repos scanned: 5
  - Archived repos: 1 (skipped, see --archived)
  - Packages affected: 2
  - Repos without composer.lock: 1
  - Files without packages matching ^typo3/cms-core$: 1
  - Requests served from the cache: 9 of 11 (oldest entry: 2d 3h old)
```

### Output Legend

By default (`--group=archived,result`), rows are grouped: FOUND (the package is in the dependency file), FILENAME MATCH (no version in the repository, but a file matches `--filename-match`), PACKAGE NOT FOUND (the package is not in it), VERSION FILE NOT FOUND (no dependency file) and PARSE ERROR (invalid dependency file). Inside each group, rows are sorted by `--sort` (default: by URL). A row without a version whose branch has a version in another path starts with `(found in diff.path)`.

In FOUND, a version in an `--affected` range is red, and the row ends with `*`. A version outside the ranges is green. A version that is no version range (e.g. `dev-main`) ends with a yellow `?`. With `--group=archived,result,affected`, FOUND is split into AFFECTED, NOT CHECKED and NOT AFFECTED. `--group=none` puts all rows in one group: the color of a row then shows its result.

With `--type=node`, the PATH column shows the lock file. A directory with both `package-lock.json` and `yarn.lock` gets a row for each file, a yellow `!` after the path, and a warning.

With `--type=nodeEngines`, a `package.json` whose `.nvmrc` or `.node-version` is outside its `engines.node` gets a yellow `!` on both rows, and a warning. As in nvm, the nearest of these files in the directory of `package.json` or above it counts.

During the scan, marks show the progress:

| Mark | Meaning |
|------|---------|
| `.` | A network request |
| `x` | A network or GitHub error; the request is sent again |
| `z` | A wait for the rate limit |
| `~` | A wait for another scan that fetches the same entry |

## Supported URL Formats

All of these formats are accepted:

```
https://github.com/orgs/YOUR_ORG/repositories
https://github.com/orgs/YOUR_ORG
https://github.com/USERNAME?tab=repositories
https://github.com/USERNAME
https://github.com/OWNER/REPO
```

## Version Comparison Logic

`--affected` takes ranges like the security advisories on packagist.org: `|` separates alternatives, `,` joins conditions that must all hold, e.g. `>=13.0.0,<13.3.5|<6.4.5`.

A row is affected if its version range and the `--affected` ranges have a version in common. An installed version (`composer.lock`, `package-lock.json`, `yarn.lock`) is a range of one version. A constraint uses the syntax of its file: Composer for `composer.json`, npm for `package.json`.

| Constraint | Versions | Affected by `<4`? |
|------------|----------|-------------------|
| `^3.2` | `>=3.2.0 <4.0.0` | Yes |
| `^4.0` | `>=4.0.0 <5.0.0` | No |
| `>=3.0 <5.0` | `>=3.0.0 <5.0.0` | Yes |
| `^4.0 \|\| ^3.0` | `>=4.0.0 <5.0.0` or `>=3.0.0 <4.0.0` | Yes |
| `~3.1` (Composer) | `>=3.1.0 <4.0.0` | Yes |
| `~3.1` (npm) | `>=3.1.0 <3.2.0` | Yes |
| `~4.1` (Composer) | `>=4.1.0 <5.0.0` | No |
| `3.*`, `3.x` | `>=3.0.0 <4.0.0` | Yes |
| `*` | all | Yes |
| `dev-main`, `latest`, `file:...` | no version range | not checked: `?` |

A pre-release is taken as its release: `1.2.3-beta.1` is 1.2.3.

## Limitations

- Does not read `pnpm-lock.yaml`
- In `yarn.lock`, uses the first entry for the package if there are several versions

## License

MIT License - feel free to use, modify, and distribute.

## Contributing

Contributions are welcome! Feel free to open issues or submit pull requests.
