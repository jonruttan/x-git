# @weight 4
# @timeout-scale 2

rm, mv and .gitignore, against git itself.  Each case builds the same
repository twice with git, has x-git act on one and git on the other,
and compares what the two say and what git then sees in each.  `%pt-make`
builds a fixture in a fresh directory from a script; `%pt-twin` runs one
command line in both and answers (SAME-OUTPUT? X-GIT-OUTPUT SAME-STATUS?).

## rm

### a file, a directory with -r, --cached and -q: as git removes them

```git
(def %pt-dir (fn (_) (def t (File temp "/tmp/x-git-pt-")) (File close (first t)) (File unlink (rest t)) (File mkdir (rest t)) (rest t)))
(def %pt-git "git -c user.email=a@b.c -c user.name=A")
(def %pt-make (fn (_ script) (def d (%pt-dir)) (Proc run! (list "/bin/sh" "-c" (Str8 append "cd " d " && git init -q -b main . && " script))) d))
(def %pt-base (Str8 append "printf 'hello\\n' > f.txt && mkdir -p sub/deep && printf x > sub/g && printf y > sub/deep/h && printf z > k.txt && git add . && " %pt-git " commit -qm init"))
; git prints rm's "(use --cached ...)" line only with advice.rmHints on, which the
; macOS runner's git has off: both sides are compared without it.
(def %pt-plain (fn (_ r) (pair (first r) (Str8 join "\n" (List filter (fn (_ l) (not (Str8 starts? "(use" l))) (Str8 split "\n" (rest r)))))))
(def %pt-twin (fn (_ script . ops)
  (def a (%pt-make script))
  (def b (%pt-make script))
  (def x (apply git-text-in (pair a ops)))
  (def g (apply git-oracle-in (pair b ops)))
  (list (equal? (%pt-plain x) (%pt-plain g)) x (equal? (git-oracle-in a "status" "--porcelain") (git-oracle-in b "status" "--porcelain"))
        (equal? (git-oracle-in a "ls-files") (git-oracle-in b "ls-files")))))
(write (list (%pt-twin %pt-base "rm" "f.txt")
             (%pt-twin %pt-base "rm" "-r" "sub")
             (%pt-twin %pt-base "rm" "--cached" "f.txt")
             (%pt-twin %pt-base "rm" "-q" "k.txt")))
```
---
    ((#t (0 . "rm 'f.txt'\n") #t #t) (#t (0 . "rm 'sub/deep/h'\nrm 'sub/g'\n") #t #t) (#t (0 . "rm 'f.txt'\n") #t #t) (#t (0 . "") #t #t))

### a directory removed whole leaves no directory behind

```git
(def %pt-r (%pt-make %pt-base))
(git-text-in %pt-r "rm" "-r" "sub")
(write (list (File exists? (Str8 append %pt-r "/sub")) (File exists? (Str8 append %pt-r "/f.txt"))))
```
---
    (#f #t)

### refusals in git's words: an unknown path, a directory without -r, a changed file

```git
(write (list (%pt-twin %pt-base "rm" "nosuch")
             (%pt-twin %pt-base "rm" "sub")
             (%pt-twin (Str8 append %pt-base " && printf more >> f.txt") "rm" "f.txt")
             (%pt-twin (Str8 append %pt-base " && printf more >> f.txt && git add f.txt") "rm" "f.txt")
             (%pt-twin (Str8 append %pt-base " && printf more >> f.txt") "rm" "-f" "f.txt")))
```
---
    ((#t (128 . "fatal: pathspec 'nosuch' did not match any files\n") #t #t) (#t (128 . "fatal: not removing 'sub' recursively without -r\n") #t #t) (#t (1 . "error: the following file has local modifications:\n    f.txt\n(use --cached to keep the file, or -f to force removal)\n") #t #t) (#t (1 . "error: the following file has changes staged in the index:\n    f.txt\n(use --cached to keep the file, or -f to force removal)\n") #t #t) (#t (0 . "rm 'f.txt'\n") #t #t))

## mv

### a file renamed, moved into a directory, a directory renamed, several moved: as git moves them

```git
(write (list (%pt-twin %pt-base "mv" "f.txt" "renamed.txt")
             (%pt-twin %pt-base "mv" "f.txt" "sub")
             (%pt-twin %pt-base "mv" "sub" "moved")
             (%pt-twin %pt-base "mv" "f.txt" "k.txt" "sub")
             (%pt-twin (Str8 append %pt-base " && printf more >> f.txt") "mv" "f.txt" "m.txt")
             (%pt-twin %pt-base "mv" "-v" "f.txt" "v.txt")))
```
---
    ((#t (0 . "") #t #t) (#t (0 . "") #t #t) (#t (0 . "") #t #t) (#t (0 . "") #t #t) (#t (0 . "") #t #t) (#t (0 . "Renaming f.txt to v.txt\n") #t #t))

### the files follow: a renamed directory's contents, and nothing left where they were

```git
(def %pt-m (%pt-make %pt-base))
(git-text-in %pt-m "mv" "sub" "moved")
(write (list (File exists? (Str8 append %pt-m "/sub")) (File read-all (Str8 append %pt-m "/moved/deep/h"))
             (git-oracle-in %pt-m "status" "--porcelain")))
```
---
    (#f "y" (0 . "R  sub/deep/h -> moved/deep/h\nR  sub/g -> moved/g\n"))

### onto a path that exists: refused, or replaced with -f

```git
(write (list (%pt-twin %pt-base "mv" "f.txt" "k.txt")
             (%pt-twin %pt-base "mv" "-f" "f.txt" "k.txt")))
```
---
    ((#t (128 . "fatal: destination exists, source=f.txt, destination=k.txt\n") #t #t) (#t (0 . "") #t #t))

### refusals in git's words

```git
(write (list (%pt-twin %pt-base "mv" "nosuch" "x")
             (%pt-twin (Str8 append %pt-base " && printf u > u.txt") "mv" "u.txt" "v.txt")
             (%pt-twin %pt-base "mv" "sub" "sub/deep")
             (%pt-twin %pt-base "mv" "f.txt" "k.txt" "sub/g")
             (%pt-twin %pt-base "mv" "-k" "nosuch" "x")))
```
---
    ((#t (128 . "fatal: bad source, source=nosuch, destination=x\n") #t #t) (#t (128 . "fatal: not under version control, source=u.txt, destination=v.txt\n") #t #t) (#t (128 . "fatal: can not move directory into itself, source=sub, destination=sub/deep/sub\n") #t #t) (#t (128 . "fatal: destination 'sub/g' is not a directory\n") #t #t) (#t (0 . "") #t #t))

### a destination whose directory is missing, or a file: refused as git 2.56 refuses it

git before 2.56 tried the rename and reported its failure, so these are
not compared with the oracle, whose version varies by runner.

```git
(def %pt-d (%pt-make %pt-base))
(write (list (git-text-in %pt-d "mv" "f.txt" "nodir/f.txt")
             (git-text-in %pt-d "mv" "f.txt" "k.txt/f.txt")
             (File exists? (Str8 append %pt-d "/f.txt"))))
```
---
    ((128 . "fatal: destination directory does not exist, source=f.txt, destination=nodir/f.txt\n") (128 . "fatal: destination is not a directory, source=f.txt, destination=k.txt/f.txt\n") #t)

## .gitignore

### every kind of pattern, nested files and info/exclude: status as git shows it

```git
(def %pt-ig (Str8 append %pt-base
  " && printf '# comment\\n*.log\\nbuild/\\n/top.tmp\\n!keep.log\\ntmp\\nsub/*.o\\n**/gen\\n  \\nspace\\\\ name\\n' > .gitignore"
  " && mkdir -p build logs sub/x deep/tmp sub/deep/gen && printf a > a.log && printf b > keep.log && printf c > top.tmp"
  " && printf d > sub/x/top.tmp && printf e > build/out && printf f > logs/l.log && printf g > tmp && printf h > deep/tmp/z"
  " && printf i > sub/o.o && printf j > o.o && printf k > sub/deep/gen/q && printf l > 'space name' && printf m > sub/deep/n.txt"
  " && printf 'local\\nn.txt\\n' > sub/.gitignore && printf 'q.txt\\n' > .git/info/exclude && printf o > q.txt"))
(def %pt-i (%pt-make %pt-ig))
(write (list (equal? (git-text-in %pt-i "status" "--porcelain") (git-oracle-in %pt-i "status" "--porcelain"))
             (git-text-in %pt-i "status" "--porcelain")))
```
---
    (#t (0 . "?? .gitignore\n?? keep.log\n?? o.o\n?? sub/.gitignore\n?? sub/x/\n"))

### add refuses an ignored path in git's words, takes it with -f, and skips ignored files under a directory

```git
(write (list (%pt-twin %pt-ig "add" "a.log")
             (%pt-twin %pt-ig "add" "-f" "a.log")
             (%pt-twin %pt-ig "add" "logs")
             (%pt-twin %pt-ig "add" ".")))
```
---
    ((#t (1 . "The following paths are ignored by one of your .gitignore files:\na.log\nhint: Use -f if you really want to add them.\nhint: Disable this message with \"git config set advice.addIgnoredFile false\"\n") #t #t) (#t (0 . "") #t #t) (#t (0 . "") #t #t) (#t (0 . "") #t #t))

### add -n prints what add would stage and stages nothing; an ignored path beside others is refused and the rest taken; -A keeps to its pathspecs

```git
(def %pt-dr (Str8 append %pt-ig " && printf more >> f.txt && rm k.txt && chmod +x sub/g && printf n > new.txt && printf p > sub/p"))
; #t when x-git and git say the same and leave the same behind, else what differs
(def %pt-dry
  (fn (_ . ops)
    (let ((r (apply %pt-twin (pair %pt-dr ops))))
      (do (Heap collect) (if (and (first r) (first (rest (rest r))) (first (rest (rest (rest r))))) #t r)))))
(write (list (%pt-dry "add" "-n" ".")
             (%pt-dry "add" "--dry-run" "sub")
             (%pt-dry "add" "-n" "-A")
             (%pt-dry "add" "-n" "sub/deep/h")
             (%pt-dry "add" "-n" "f.txt" "a.log")
             (%pt-dry "add" "f.txt" "a.log")
             (%pt-dry "add" "-A" "sub")
             (%pt-dry "add" "-n")
             (first (rest (%pt-twin %pt-dr "add" "-n" "new.txt" "k.txt" "f.txt")))))
```
---
    (#t #t #t #t #t #t #t #t (0 . "add 'f.txt'\nremove 'k.txt'\nadd 'new.txt'\n"))

### add -u stages the changes and removals of tracked files and nothing untracked: whole, by pathspec, with -n, a conflict, a file now a directory; the refusals

```git
(def %pt-whole (list (%pt-dry "add" "-u")
             (%pt-dry "add" "--update" "sub")
             (%pt-dry "add" "-n" "-u")
             (%pt-dry "add" "-u" "k.txt" "sub/deep")
             (%pt-dry "add" "-u" "new.txt" "f.txt" "sub/p")
             (%pt-dry "add" "-u" "new.txt" "nope")
             ; the runners' git words this one differently: ours is checked as text
             (rest (%pt-twin %pt-dr "add" "-u" "-A"))
             (first (rest (%pt-twin %pt-dr "add" "-u" "a.log")))))
; one file in conflict, another whose place a directory has taken
(def %pt-dr (Str8 append %pt-base
  " && git checkout -q -b s && printf s > f.txt && " %pt-git " commit -qam s && git checkout -q main && printf m > f.txt && "
  %pt-git " commit -qam m && { " %pt-git " merge s; rm k.txt; mkdir k.txt; printf z > k.txt/z; }"))
(write (list %pt-whole
             (%pt-dry "add" "-n" "-u") (%pt-dry "add" "-u") (%pt-dry "add" "-A") (%pt-dry "add" "k.txt")
             (first (rest (%pt-twin %pt-dr "add" "-n" "-u")))))
```
---
    ((#t #t #t #t #t #t ((128 . "fatal: options '-A' and '-u' cannot be used together\n") #t #t) (128 . "error: pathspec 'a.log' did not match any file(s) known to git\n")) #t #t #t #t (0 . "add 'f.txt'\nremove 'k.txt'\n"))

### a directory ignored takes a tracked directory's untracked files with it

```git
(def %pt-j (%pt-make (Str8 append %pt-ig " && printf 'sub/\\n' >> .gitignore")))
(write (list (equal? (git-text-in %pt-j "status" "--porcelain") (git-oracle-in %pt-j "status" "--porcelain"))
             (git-text-in %pt-j "status" "--porcelain")))
```
---
    (#t (0 . "?? .gitignore\n?? keep.log\n?? o.o\n"))

## a submodule's own files

### add takes none of them, whole, by directory or by name; clean leaves them, its .git there or not

```git
(def %pt-sub (fn (_ dir) (Str8 append "git init -q -b main " dir " && (cd " dir " && printf i > in && git add in && " %pt-git " commit -qm in) && ")))
(def %pt-dr (Str8 append "mkdir d && " (%pt-sub "m") (%pt-sub "d/s") %pt-base " && printf u > m/new && printf u > d/s/new && printf w > d/w"))
(def %pt-in (list (%pt-dry "add" "-A")
                  (%pt-dry "add" "-n" "-A")
                  (%pt-dry "add" "d")
                  (%pt-dry "add" "m/")
                  (%pt-dry "add" "f.txt" "m/new" "nope")
                  (%pt-dry "add" "-u" "d/s/in")
                  (%pt-dry "clean" "-d" "-f" "-f")
                  (first (rest (%pt-twin %pt-dr "add" "m/new")))))
(def %pt-bare (Str8 append %pt-dr " && rm -rf m/.git"))
(def %pt-c (%pt-make %pt-bare))
(write (list %pt-in (git-text-in %pt-c "clean" "-d" "-f") (File exists? (Str8 append %pt-c "/m/new")) (File exists? (Str8 append %pt-c "/d/w"))))
```
---
    ((#t #t #t #t #t #t #t (128 . "fatal: Pathspec 'm/new' is in submodule 'm'\n")) (0 . "Removing d/w\n") #t #f)
