# x-git

<p align="center"><img src="docs/bitwise-banner.svg" alt="x-git, with Bitwise the owl" width="100%"></p>

git, written in [x-lang](https://github.com/jonruttan/x-lang) and loaded as
a lang.

    x -l git -- [-C <path>] <command> [<args>]

    x -l git -- clone https://example.org/project.git
    x -l git -- -C project log --oneline -5
    x -l git -- -C project commit -m 'a change'
    x -l git -- -C project push

The reference is git itself (`/usr/bin/git`): output, refusals and exit
statuses are compared with it, and the spec suite makes its fixture
repository with it.  The digests and compression git needs are x-lang
codecs, written in x and compiled, so the bundle runs where nothing but
the kernel and x are installed (x-os).

## Commands

| Area | Commands |
|---|---|
| Repositories | `init`, `clone`, `config` |
| Changes | `status`, `add`, `rm`, `mv`, `commit`, `restore`, `reset`, `clean` |
| History | `log`, `show`, `diff`, `reflog`, `describe` |
| Branches and tags | `branch`, `tag`, `checkout`, `switch`, `merge`, `revert`, `cherry-pick` |
| Remotes | `fetch`, `pull`, `push`, `ls-remote`, over a path, `file://`, ssh and smart http(s) |
| Plumbing | `cat-file`, `hash-object`, `rev-parse`, `ls-tree`, `ls-files`, `check-ignore` |
| Services | `upload-pack`, `receive-pack` |

Not served: `rebase`, `stash`, `blame`, `bisect`, `grep`,
`remote`, `submodule`, `worktree`, `gc` and `repack`, `apply`, `am` and
`format-patch`, `archive`, `notes`, and annotated or signed tags (`tag`
makes lightweight ones).  Repositories are SHA-1; the index is written at
version 2.  Any other command is refused as git refuses an unknown one.
A symbolic link is kept as git keeps one: the text it holds, mode
120000, whatever it points at, and written back as a link.

## Security

x-git has had no independent review.  It is checked against git for what
it prints and writes, which is not evidence about a repository, a pack or
a server made to misbehave.

- **https** is x-lang's own TLS, through `x/net/http`.  The server's certificate
  is checked against Mozilla's roots unless `http.sslVerify` is false or
  `GIT_SSL_NO_VERIFY` is set.  The TLS and the codecs under it have had
  no review either, and their arithmetic is not constant-time.
- **No credentials** are sent over http or https: there is no
  `Authorization` header, credential helper or prompt, so a repository
  that asks for a login cannot be reached that way.
- **ssh** is whichever client git would choose (`GIT_SSH_COMMAND`,
  `core.sshCommand`, `GIT_SSH`, then `ssh`); its security is that
  client's.
- **A pack** that arrives is checked against its trailing checksum.

## Served

The detail of each command:

- `--version`, `-v`, `version`; `-C <path>`; `-c <name>=<value>`
- `config`: get, set, `--add`, `--unset`, `--unset-all`,
  `--remove-section`, `--list`, with `--global`, `--system`, `--local` or
  `-f <file>`, `--bool`/`--int`, `--show-origin`, `--show-scope`; and the
  `get`, `set`, `unset`, `list` and `remove-section` subcommands.  Every
  command reads configuration as git does: the system's file, the
  user's (`~/.gitconfig` and the XDG one), the repository's, then `-c`
  and `GIT_CONFIG_COUNT`, the last value winning; files parsed and
  written as git parses and writes them (includes are not followed)
- `hash-object [-t <type>] [-w] [--stdin] <file>...`: an object's name,
  and with `-w` the object written loose, zlib-compressed
- `cat-file (-t | -s | -p | -e) <object>` and `cat-file <type> <object>`
  on loose and packed objects (OFS and REF deltas applied); a tree printed
  as git prints one
- `rev-parse [--short[=<n>]] <revision>...`: `--short` one revision
  abbreviated, to seven digits or `<n>` (four at the least), longer while
  another object begins the same way
- `ls-tree [-r] [-t] [-l] [--name-only] <tree-ish> [<path>...]`
- `log [-s] [-p] [--stat] [--numstat] [--raw] [--name-only | --name-status]
  [--oneline | --pretty=<format> | --format=<format>] [-<number> |
  -n <number>] [<revision>...] [[--] <path>...]`, newest committer time
  first, in show's forms, a user's format ending each commit
  (`--format`, `tformat:`) or set between them (`format:`); with `-p` or
  another form each commit's change as show draws it, a merge's not
  drawn.  Revisions as `X`, `^X`, `A..B` and `A...B`; paths keep the
  commits that change them, by git's default history simplification
  (a commit the same at the paths as a parent left out, the walk
  following that parent alone), the forms drawn at the paths.  Without
  `--`, an operand that is both a revision and a file is refused, as
  git refuses it
- `show [-s] [-p] [--stat] [--numstat] [--raw] [--name-only | --name-status]
  [--oneline | --pretty=<format> | --format=<format>] [<object>...]`: a
  commit with its patch, or the forms asked for, against its first
  parent (with more than one: the raw lines, the numstat, the stat, a
  blank line, the patch, `---` before them when the stat and the patch
  are both drawn; `--name-only` or `--name-status` in place of them
  all), an annotated tag then what it tags, a tree's entries, a blob's
  text; `-s` read in order as git reads it, clearing the forms before
  it, a name form after it refused; git's forms (oneline, short,
  medium, full, fuller) and its placeholders for a format of one's own
  (%H %h %T %t %P %p %s %b %B %an %ae %ad %cn %ce %cd %n %%), an empty
  format drawing no header and no separator, any other spec refused as
  git refuses it.  A merge's combined diff is not drawn, nor its raw
  lines or names; its counts are, against its first parent
- `ls-files [-c] [-s] [-o] [-i] [--exclude-standard]` and
  `status [-s | --porcelain] [--ignored[=traditional|matching|no]]` from
  the index, the untracked paths as `.gitignore` leaves them and, when
  asked, the ignored ones; a file's execute bit a change, as in `diff`,
  unless `core.fileMode` is false; git's hints left out when
  `advice.statusHints` is false; a path turned from a link to a file or
  back a typechange (`T`); a detached HEAD named as `branch` names it
- `add [-n] [-A | -u] [-f] <pathspec>...`: the blobs written, the index written
  (version 2); `-n` (`--dry-run`) prints what would be added or removed
  and stages nothing; `-u` takes tracked files only, their changes and
  removals; an ignored path is refused and the rest still taken
- `commit -m <message> [-a] [-q] [--amend] [--no-edit]`: the trees from the index
  (with `-a`, the index first takes each tracked file as the working tree
  has it -- changed, removed, its mode, a conflict resolved -- and is put
  back when nothing is committed; paths with `-a` are refused), the
  commit with the identity and time git takes -- `GIT_AUTHOR_*` and
  `GIT_COMMITTER_*`, then `author.*` or `committer.*`, then `user.name` and
  `user.email` from the configuration, then `EMAIL` for the address,
  else git's guess from the account and the host, and the clock; a guess
  noted after the summary's first line as git notes it, one git cannot
  trust refused
  -- the branch moved; the summary as git prints it, its
  line counts from a line diff, a file created, deleted or changed in
  mode on a line of its own.  A merge in progress is concluded: its
  second parent from `MERGE_HEAD`, its message from `MERGE_MSG` when no
  `-m` is given; a path still in conflict refuses it.  So is a revert or
  a cherry-pick, a cherry-pick by the picked commit's author.  `--amend`
  replaces the last commit: its parents and its author kept, its message
  from `-m` or, with `--no-edit`, its own; refused with nothing to amend,
  in a merge or a cherry-pick, and when the commit would be left empty
- status tells of a revert or a cherry-pick in progress, a sequence of
  them too, as git does
- `diff [--cached] [--merge-base] [--stat] [--numstat] [--raw] [--name-only | --name-status] [<revision> [<revision>] | <A>..<B> | <A>...<B>] [--] [<path>...]`:
  git's unified form, hunks with three lines of context headed by the
  line git's default takes for a function; the edit script as git's
  xdiff makes it (Myers, its cut-offs for an expensive comparison, and
  its sliding of each change, by the indent heuristic where nothing else
  decides); `--stat` fitted to 80 columns (or `COLUMNS`) as git fits it,
  a binary file its `Bin OLD -> NEW bytes` row; `--numstat` (a binary
  file `-` and `-`) and `--raw` (a working file named by zeros unless it
  is the index's, or is added where renames were looked for) printed
  before it, `--name-only` or `--name-status` in
  place of them all; a binary file, a NUL in its first 8000 bytes,
  `Binary files ... differ` in the patch;
  renames found as git finds them -- a file deleted and one added that
  is the same blob, else half or more alike -- one change: `similarity
  index`, `rename from` and `rename to` in the patch, `OLD => NEW` in
  `--stat` and `--numstat`, `R` and the similarity in `--raw` and
  `--name-status` (and in `log -p`, `log --stat`, `show`, and commit's
  summary, its `rename` line);
  a mode changed alone, its `old mode` and `new mode` lines and nothing
  more; a path turned from a link to a file or back, a deletion and a
  creation, as git draws a typechange; operands placed as git places
  them, one that is neither a revision nor a path in the working tree
  refused in its words; `A...B` the merge base of A and B against B, an
  end left empty HEAD, of several bases the newest with git's warning,
  refused with none, or beside another revision or `--cached`;
  `--merge-base` from the merge base of a revision and HEAD to the
  working directory or, `--cached`, the index, or of two revisions to the
  second, refused unless there is just one merge base, and with a range
- `init [-q] [-b <branch>] [<directory>]`, the first branch `init.defaultBranch`
  when no `-b` is given (the hints git prints for an unnamed first branch
  are not printed), `branch [-d] [<branch> [<start>]]`, `branch (-l |
  --list) [<pattern>...]` the branches a glob takes (`*` across slashes),
  a detached HEAD listed first as git words it, at or from what was
  checked out,
  `tag [-d] [<tag> [<object>]]` (lightweight tags only)
- `checkout <branch> | <commit>`, `checkout -b <new> [<start>]`, `switch [-c <new>] <branch>`,
  `checkout --detach` and `switch --detach [<commit>]` (`-d`; switch asks a
  commit or a tag for it, as git; leaving a detached HEAD says where it was):
  the working directory and index set to the tree, a path with changes of
  its own stopping the move in git's words, one the move leaves alone
  carried along and listed after, as git lists it (`checkout` alone only
  lists); `checkout -- <path>...` and
  `restore [-s <tree>] [-S] [-W] <path>...` (the working directory from the
  index, `--staged` the index from HEAD, `--source` from a commit or tree,
  a path the source lacks taken out); paths in conflict refused, as git
  refuses them (switch refusing while a merge, cherry-pick or revert is
  under way), a switch that works giving up what was; `-q` on each says nothing when it
  works, a refusal still told
- a remote by path, or by url: `file:///path`, `ssh://[user@]host[:port]/path`
  or scp's `[user@]host:path`.  Over ssh the service is run on the host
  as git runs it, `ssh [-p port] host "git-upload-pack '/path'"`, the
  ssh chosen as git chooses one: `GIT_SSH_COMMAND`, `core.sshCommand`,
  `GIT_SSH`, then `ssh` -- on x-os, x-ssh's client.  `http[s]://host[:port]/path`
  is git's smart http protocol, for ls-remote, clone, fetch and push;
  https checks the server's certificate unless `http.sslVerify` is false
  or `GIT_SSL_NO_VERIFY` is set
- `clone [-q] <repository> [<directory>]` from a local path or a url: the
  objects copied, or brought as one pack over git's pack protocol from
  `git-upload-pack`; the source's branches as
  `refs/remotes/origin/*`, its tags, one local branch for its HEAD
  branch, the remote and branch config, the tree checked out
- `fetch [<repository>]`: every branch of the remote to
  `refs/remotes/<remote>/*`, the tags that point into what it now has,
  `FETCH_HEAD`; by path, or by url over the pack protocol, negotiating
  what this repository has so only the rest is sent
- `merge [--ff-only] [<commit>] | --abort` and `pull [--ff-only |
  --no-rebase] [<repository> [<branch>]]`: a fast-forward when the commit
  -- the upstream when none is named, what the fetch marks for merging for
  pull -- has the branch in its history; otherwise a three-way merge from
  the merge base (several merged into one first, as git's ort does), into
  a merge commit, or with the conflicts marked in the
  files, staged 1, 2 and 3 in the index and `MERGE_HEAD` left for `commit`
  (content, add/add, modify/delete, rename/delete and rename/rename
  conflicts).  A file renamed on one side is merged under its new name,
  renames found as git finds them (the same blob, else half or more alike
  by git's measure).  A file added to a directory the other side renamed
  follows it as `merge.directoryRenames` says -- in conflict at its new
  path by default, moved with `true`, left with `false` -- and a
  directory split between new homes stops the merge.  git's report,
  diffstat (renames as `OLD => NEW`) and messages; a change of the working
  directory's own in the way refused in git's words; pull merges diverged
  histories when `--no-rebase` or `pull.rebase=false` says to
- `push [-f] [-d] [--tags] [-u] [<repository> [<refspec>...]]`: refspecs
  as git takes them (`src`, `src:dst`, `:dst` to delete, `+src:dst` to
  force, a revision to a full ref), by path or by url to
  `git-receive-pack`, every update in one batch with the pack of what the
  remote lacks and its report read back; a ref refused as git refuses it
  -- not a fast-forward, work the remote has that this repository has
  not seen, a tag that exists, the checked-out branch of a non-bare
  remote -- unless forced; git's line for each ref and its hint; the
  tracking refs moved, and with `-u` each branch's upstream recorded
- `ls-remote [<repository>]`: what the remote's service advertises
- `upload-pack <directory>` and `receive-pack <directory>`: the services
  git runs on the far end of a fetch or a push, on standard input and
  output -- `git clone --upload-pack='x -l git -- upload-pack' file://...`
  and `git push --receive-pack='x -l git -- receive-pack' ...` take them
  as they take git's own; refusals (HEAD's branch deleted, a non-bare
  repository's checked-out branch updated) in receive-pack's words
- packs written with deltas, bases chosen as git's pack-objects chooses
  them; thin packs both ways: a push or a served fetch builds on what
  the far end has, and a thin pack that arrives is completed with its
  bases from this repository, as `index-pack --fix-thin` completes one
- `reset [--soft | --mixed | --hard] [-q] [<commit>] [[--] <pathspec>...]`:
  HEAD's branch (or HEAD, detached) moved and `ORIG_HEAD` left; the index
  set too (mixed) or the index and the working directory (hard), a merge
  in progress given up; with paths, their index entries alone.  git's
  report of the changes left unstaged, or of where a hard reset lands
- `revert [--no-edit] [-n] <commit>...`, `revert --continue | --skip |
  --abort | --quit`: commits' changes undone by merge's three-way merge
  -- several in the order given, a range newest first -- each committed
  with git's message (`Revert "..."`, `Reapply "..."` for a revert of a
  revert), edited first in git's editor unless `--no-edit`; a conflict
  left with `REVERT_HEAD` and `MERGE_MSG` for `--continue` or `commit`,
  a revert that changes nothing stopped as git stops it.  A merge, which
  needs `-m`, is refused
- `cherry-pick [-e] [-n] [-x] [--ff] [--allow-empty] <commit>...`,
  `cherry-pick --continue | --skip | --abort | --quit`: commits' changes
  made again on HEAD by the same merge -- several in the order given, a
  range (`A..B`, `^A B`) oldest first, as git's walk lists them -- each
  committed with its own message and author (`-x` notes the commit
  picked, `-e` edits the message first, `-n` stages them all, `--ff`
  moves HEAD to a commit whose parent it is); a conflict, or a pick that
  changes nothing, left with `CHERRY_PICK_HEAD` and `MERGE_MSG` for
  `--continue` or `commit`.  A merge, which needs `-m`, is refused
- several commits are git's sequencer's: `.git/sequencer` kept as git
  keeps it (where it began, the steps left, the options, HEAD as it was
  last left), so a stopped sequence goes on with `--continue`, leaves a
  commit out with `--skip`, goes back to where it began with `--abort`
  (or, HEAD moved since, leaves it be) and is forgotten with `--quit`
- `rm [-r] [--cached] [-f] <pathspec>...`, `mv <source>... <destination>`;
  `.gitignore`, `.git/info/exclude` and `core.excludesFile` (or
  `~/.config/git/ignore`) as gitignore(5) reads them, and
  `check-ignore [-q] [-v [-n]] [--no-index] <pathname>...` or
  `--stdin [-z]`, which says what they ignore and, with -v, which pattern
  decides, its paths quoted as git quotes them
- `clean [-d] [-f] [-n] [-q] [-e <pattern>] [-x | -X] [<pathspec>...]`:
  the untracked files removed (with -x the ignored too, with -X only
  they), with -d the untracked directories, a repository inside this one
  only with -f twice; refused without -f or -n while
  `clean.requireForce` holds
- the reflog: each move of a ref appended to `.git/logs` as git appends
  it -- by commit, branch, checkout and switch, reset, merge and pull,
  revert, clone, fetch, push and receive-pack, in git's words, HEAD's
  log beside its branch's, the refs `core.logAllRefUpdates` says (by
  default HEAD, branches and remote-tracking refs, none in a bare
  repository), a deleted branch's log gone with it.  `reflog [show] [-n
  <number>] [<ref>...]` and `reflog exists <ref>` read it back
- an object named in full, by a unique hex prefix of four digits or more,
  or by a revision: `HEAD` or `@`, a branch or tag (loose or in
  `packed-refs`, looked up as gitrevisions(7) does), with `~N`, `^N`,
  `^{tree}`, `^{commit}`, `^{}`, `@{N}` (an earlier value from the
  reflog, `@{N}` alone the current branch's), `@{DATE}` (the value then,
  the date read as git's approxidate reads its common forms), `@{u}` and
  `@{upstream}` (the branch's upstream, through the remote's fetch
  refspecs), `^{/TEXT}` and `:/TEXT` (the newest commit whose message
  matches, from the revision or from every ref), and `:PATH`; `@{-N}`
  the branch checked out N switches ago, as `checkout -` and `switch -`
  take it
- the repository found from the working directory or any parent
- an unknown command or option, refused as git refuses it; a command's
  options read as git's option parser reads them, `--no-<option>` taking
  back the option before it and a flag given a value refused (log, show,
  reflog, diff and rev-parse read theirs as git's revision parser does)

## Install and test

It needs x-lang at the release `bundle.xon` declares.

    make install          # into <share>/bundles/git
    make test             # the spec suite
    make check            # the suite against tests/contract/known-failures.txt
    make card             # docs/card.md: its format, its row and its programs

Set `X=/path/to/x` to use a particular x.  The suite needs `git` on the
path for its fixture and as the reference.

[docs/card.md](docs/card.md) is the card: the commands in tables, and
programs of them that `make card` runs, each in a repository it makes.

`tests/oracle/ssh.sh` is the live test over ssh, x at every hop: x-git
clones, fetches and pushes through x-ssh's client and server, with
x-git's own services on the far side, and git checks what lands.

    X=/path/to/x X_BUNDLE_DIR=DIR/ sh tests/oracle/ssh.sh [PORT]

DIR holds this tree and x-ssh, each found by the name its bundle.xon gives.

## Layout

    bundle.xon            what the bundle is: name, dialect, required release, entry
    lib/git/run.x         the entry, git/run
    lib/git/base.x        the parts, assembled
    lib/git/objects.x     the object store: loose objects read and written, names, trees
    lib/git/packs.x       packed objects: the index, entries, deltas
    lib/git/delta.x       deltas made, as git's diff-delta makes them
    lib/git/refs.x        refs, loose and packed; revision names to objects
    lib/git/reflog.x      the reflog: moves appended, entries read
    lib/git/opts.x        a command's options read as git reads them
    lib/git/commands.x    cat-file, hash-object, rev-parse
    lib/git/history.x     ls-tree, log, show, reflog
    lib/git/describe.x    describe: a commit named from its nearest tag
    lib/git/index.x       the index read; ls-files, status
    lib/git/stage.x       the index written; add, commit
    lib/git/ident.x       who and when, for commits and the reflog
    lib/git/when.x        dates read as approxidate reads them, and written
    lib/git/work.x        the working tree as git sees it: a link as itself
    lib/git/config.x      configuration read and written; config
    lib/git/diff.x        lines compared: diff, and the summary commit prints
    lib/git/repo.x        init, branch, tag
    lib/git/checkout.x    the working directory set to a tree: checkout, switch, restore
    lib/git/clone.x       a repository copied from a path or fetched by url
    lib/git/remote.x      fetch, push and ls-remote, by path or by wire
    lib/git/protocol.x    the client side of git's pack protocol
    lib/git/wire.x        a git service on two pipes, spoken in pkt-lines
    lib/git/http.x        git's smart http transport
    lib/git/quote.x       paths quoted as git quotes them
    lib/git/serve.x       upload-pack and receive-pack, the services
    lib/git/merge.x       merge and pull
    lib/git/reset.x       reset
    lib/git/sequencer.x   what revert and cherry-pick share: the steps, and the sequencer
    lib/git/revert.x      revert
    lib/git/pick.x        cherry-pick
    lib/git/ancestry.x    the merge base
    lib/git/threeway.x    files and trees merged three ways
    lib/git/renames.x     renames, as git finds them
    lib/git/paths.x       rm, mv
    lib/git/ignore.x      gitignore(5)
    lib/git/cli.x         the command line: git-options, git-plan, git-run, git-main
    tests/                the spec suite and its runner, gate and harness

## Licence

MIT No Attribution (MIT-0). See [LICENSE](LICENSE).
