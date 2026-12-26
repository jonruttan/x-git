# @weight 2

init, branch and tag, against git itself.  The refs fixture (packed tags
and branches, one loose branch) serves branch and tag; init makes a
repository of its own.

## init

### a repository made by x-git, grown by x-git, read by git

```git
(def %rp-t (File temp "/tmp/x-git-in-"))
(File close (first %rp-t))
(File unlink (rest %rp-t))
(def %rp (rest %rp-t))
(def %rp-r (git-run (git-plan (list "init" "-b" "main" %rp))))
(File write-all (Str8 append %rp "/a.txt") "a\n")
(Proc run! (list "/bin/sh" "-c" (Str8 append "cd " %rp " && git config user.email a@b.c && git config user.name A")))
(git-text-in %rp "add" "a.txt")
(def %rp-c (git-text-in %rp "commit" "-m" "first"))
(write (list (first (rest (rest %rp-r)))
             (str=? (first (rest %rp-r)) (Str8 append "Initialized empty Git repository in " %rp "/.git/\n"))
             (Str8 trim (File read-all (Str8 append %rp "/.git/HEAD")))
             (Str8 starts? "[main (root-commit) " (rest %rp-c))
             (git-oracle-in %rp "log" "--format=%s")
             (first (git-oracle-in %rp "fsck" "--strict"))
             (git-oracle-in %rp "status" "--porcelain")
             (git-text-in %rp "branch")
             (str=? (first (rest (git-run (git-plan (list "init" "-b" "main" %rp)))))
                    (Str8 append "Reinitialized existing Git repository in " %rp "/.git/\n"))))
```
---
    (0 #t "ref: refs/heads/main" #t (0 . "first\n") 0 (0 . "") (0 . "* main\n") #t)

## branch

### the list, packed and loose branches together, the current one starred

```git
(def %rf (git-fixture-refs))
(write (list (git-text-in %rf "branch") (equal? (git-text-in %rf "branch") (git-oracle-in %rf "branch"))))
```
---
    ((0 . "  loose\n* main\n  side\n") #t)

### a branch made by x-git at a revision, seen by git; made twice, refused

```git
(def %rf (git-fixture-refs))
(write (list (git-text-in %rf "branch" "feat" "HEAD~1")
             (git-oracle-in %rf "branch")
             (equal? (git-oracle-in %rf "rev-parse" "feat") (git-oracle-in %rf "rev-parse" "HEAD~1"))
             (equal? (git-text-in %rf "branch" "feat") (git-oracle-in %rf "branch" "feat"))))
```
---
    ((0 . "") (0 . "  feat\n  loose\n* main\n  side\n") #t #t)

### deleted: a loose branch, and a packed one taken out of packed-refs

```git
(def %rf (git-fixture-refs))
(def %rp-short (fn (_ rev) (Str8 sub 0 7 (Str8 trim (rest (git-oracle-in %rf "rev-parse" rev))))))
(def %rp-feat (%rp-short "feat"))
(def %rp-side (%rp-short "side"))
(write (list (str=? (rest (git-text-in %rf "branch" "-d" "feat")) (Str8 append "Deleted branch feat (was " %rp-feat ").\n"))
             (str=? (rest (git-text-in %rf "branch" "-d" "side")) (Str8 append "Deleted branch side (was " %rp-side ").\n"))
             (git-oracle-in %rf "branch")
             (first (git-oracle-in %rf "rev-parse" "--verify" "-q" "side"))
             (first (git-text-in %rf "branch" "-d" "main"))
             (first (git-oracle-in %rf "branch" "-d" "main"))))
```
---
    (#t #t (0 . "  loose\n* main\n") 1 1 1)

### --list and -l: the branches a pattern takes, `*` across slashes, in case; refused beside -d

```git
(def %bl-d (let ((t (File temp "/tmp/x-git-bl-"))) (do (File close (first t)) (File unlink (rest t)) (File mkdir (rest t)) (rest t))))
(Proc run! (list "/bin/sh" "-c"
  (Str8 append "cd \"$0\" && git init -q -b main . && git config user.email a@b.c && git config user.name A"
    " && echo a >a && git add a && git commit -q -m one"
    " && for b in feat/x feat/y/z fix x.y; do git branch $b; done && git pack-refs --all && git branch loose")
  %bl-d))
(def %bl-same? (fn (_ . ops) (let ((x (apply git-text-in (pair %bl-d (pair "branch" ops)))) (g (apply git-oracle-in (pair %bl-d (pair "branch" ops))))) (do (Heap collect) (if (equal? x g) #t (list x g))))))
(def %bl-status (fn (_ . ops) (let ((x (apply git-text-in (pair %bl-d (pair "branch" ops)))) (g (apply git-oracle-in (pair %bl-d (pair "branch" ops))))) (do (Heap collect) (list (first x) (first g))))))
(write (list (%bl-same? "--list") (%bl-same? "-l") (%bl-same? "--list" "feat*") (%bl-same? "--list" "f*") (%bl-same? "-l" "fix" "feat/x")
             (%bl-same? "--list" "?ix") (%bl-same? "--list" "[fm]*") (%bl-same? "--list" "MAIN") (%bl-same? "--list" "nope")
             (%bl-same? "fix" "--list") (%bl-same? "--list" "--" "feat/x") (%bl-same? "--list=feat")
             (git-text-in %bl-d "branch" "-l" "feat/*")
             (%bl-status "--list" "-d" "fix") (%bl-status "-d" "--list" "fix")))
```
---
    (#t #t #t #t #t #t #t #t #t #t #t #t (0 . "  feat/x\n  feat/y/z\n") (129 129) (129 129))

### a detached HEAD listed first, matched as HEAD: at a commit, a tag, a remote branch, a branch, and from one after a commit

```git
(def %bl-d (let ((t (File temp "/tmp/x-git-bl-"))) (do (File close (first t)) (File unlink (rest t)) (File mkdir (rest t)) (rest t))))
(Proc run! (list "/bin/sh" "-c"
  (Str8 append "cd \"$0\" && git init -q -b main . && git config user.email a@b.c && git config user.name A"
    " && echo a >a && git add a && git commit -q -m one && git branch fix && git tag v1 && git update-ref refs/remotes/origin/fix fix")
  %bl-d))
(def %bl-sh (fn (_ cmd) (Proc run! (list "/bin/sh" "-c" (Str8 append "cd \"$0\" && " cmd) %bl-d))))
(def %bl-same? (fn (_ . ops) (let ((x (apply git-text-in (pair %bl-d (pair "branch" ops)))) (g (apply git-oracle-in (pair %bl-d (pair "branch" ops))))) (do (Heap collect) (if (equal? x g) #t (list x g))))))
(%bl-sh "git checkout -q --detach")
(def %at-head (list (%bl-same?) (%bl-same? "--list" "HEAD") (%bl-same? "-l" "*") (%bl-same? "-l" "f*") (Str8 starts? "* (HEAD detached at " (rest (git-text-in %bl-d "branch" "-l" "H*")))))
(%bl-sh "git checkout -q main && git checkout -q v1")
(def %at-tag (%bl-same?))
(%bl-sh "git checkout -q main && git checkout -q origin/fix")
(def %at-remote (%bl-same?))
(%bl-sh "git checkout -q main && git checkout -q --detach fix")
(def %at-branch (%bl-same?))
(%bl-sh "echo b >>a && git commit -q -am two")
(def %from (list (%bl-same?) (Str8 starts? "* (HEAD detached from " (rest (git-text-in %bl-d "branch")))))
(write (list %at-head %at-tag %at-remote %at-branch %from))
```
---
    ((#t #t #t #t #t) #t #t #t (#t #t))

### status words a detached HEAD as branch does: at a tag, a remote branch, a full ref, a commit; from one after a commit; on no branch with no checkout logged

```git
(def %sd-d (let ((t (File temp "/tmp/x-git-sd-"))) (do (File close (first t)) (File unlink (rest t)) (File mkdir (rest t)) (rest t))))
(Proc run! (list "/bin/sh" "-c"
  (Str8 append "cd \"$0\" && git init -q -b main . && git config user.email a@b.c && git config user.name A"
    " && echo a >a && git add a && git commit -q -m one && git commit -q --allow-empty -m two"
    " && git update-ref refs/tags/v1 HEAD~1 && git update-ref refs/remotes/origin/main HEAD~1")
  %sd-d))
(def %sd-sh (fn (_ cmd) (Proc run! (list "/bin/sh" "-c" (Str8 append "cd \"$0\" && " cmd) %sd-d))))
; #t when x-git's status and git's are the same, else both
(def %sd-same?
  (fn (_)
    (let ((x (git-text-in %sd-d "status")) (g (git-oracle-in %sd-d "status")))
      (do (Heap collect) (if (equal? x g) #t (list x g))))))
(def %sd-first (fn (_) (first (Str8 split "\n" (rest (git-text-in %sd-d "status"))))))
(%sd-sh "git checkout -q v1")
(def %sd-tag (list (%sd-same?) (%sd-first)))
(%sd-sh "git commit -q --allow-empty -m three")
(def %sd-from (list (%sd-same?) (%sd-first)))
(%sd-sh "git checkout -q main && git checkout -q origin/main")
(def %sd-remote (%sd-same?))
(%sd-sh "git checkout -q main && git checkout -q refs/heads/main")
(def %sd-ref (list (%sd-same?) (%sd-first)))
(%sd-sh "git checkout -q main && git checkout -q HEAD~1 && echo b >a")
(def %sd-commit (%sd-same?))
(%sd-sh "git checkout -q a && git checkout -q main && h=$(git rev-parse HEAD) && rm .git/logs/HEAD && echo $h >.git/HEAD")
(def %sd-none (list (%sd-same?) (%sd-first)))
(write (list %sd-tag %sd-from %sd-remote %sd-ref %sd-commit %sd-none))
```
---
    ((#t "HEAD detached at v1") (#t "HEAD detached from v1") #t (#t "HEAD detached at refs/heads/main") #t (#t "Not currently on any branch."))

## tag

### the list, a tag made at a revision and seen by git, a tag deleted

```git
(def %rf (git-fixture-refs))
(write (list (git-text-in %rf "tag") (equal? (git-text-in %rf "tag") (git-oracle-in %rf "tag"))
             (git-text-in %rf "tag" "t2" "HEAD~1")
             (equal? (git-oracle-in %rf "rev-parse" "t2") (git-oracle-in %rf "rev-parse" "HEAD~1"))
             (git-oracle-in %rf "tag")
             (str=? (rest (git-text-in %rf "tag" "-d" "t2"))
                    (Str8 append "Deleted tag 't2' (was " (Str8 sub 0 7 (Str8 trim (rest (git-oracle-in %rf "rev-parse" "HEAD~1")))) ")\n"))
             (git-oracle-in %rf "tag")))
```
---
    ((0 . "light\nv1\n") #t (0 . "") #t (0 . "light\nt2\nv1\n") #t (0 . "light\nv1\n"))
