# @weight 4

Refs and revision names, against git itself.  The refs fixture has two
commits, an annotated tag on the first, a lightweight tag and a branch --
all of them packed into .git/packed-refs -- and one loose branch made
after; HEAD is symbolic.  Every expectation is git's own answer on it.

## rev-parse

### every spelling of a revision answers as git does

```git
(def %rf (git-fixture-refs))
(def %rf-same?
  (fn (_ rev) (equal? (git-text-in %rf "rev-parse" rev) (git-oracle-in %rf "rev-parse" rev))))
(write (List map %rf-same?
  (list "HEAD" "HEAD~1" "HEAD^" "HEAD~2" "main" "side" "loose" "refs/heads/main" "heads/main" "tags/v1"
        "v1" "light" "v1^{}" "v1^{commit}" "HEAD^{tree}" "HEAD^{commit}" "light^{tree}" "HEAD~1^{tree}"
        "HEAD:f.txt" "HEAD:sub" "HEAD:sub/g" "HEAD~1:f.txt" "v1:f.txt" "HEAD:")))
```
---
    (#t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t #t)

### the annotated tag is its own object; peeled, it is the commit

```git
(def %rf (git-fixture-refs))
(write (list (git-text-in %rf "cat-file" "-t" "v1")
             (git-text-in %rf "cat-file" "-t" "v1^{}")
             (equal? (git-text-in %rf "cat-file" "-p" "v1") (git-oracle-in %rf "cat-file" "-p" "v1"))
             (equal? (git-text-in %rf "rev-parse" "v1^{}") (git-text-in %rf "rev-parse" "HEAD~1"))))
```
---
    ((0 . "tag\n") (0 . "commit\n") #t #t)

### the packed and the loose branch both resolve, to the same commit

```git
(def %rf (git-fixture-refs))
(write (list (File exists? (Str8 append %rf "/.git/refs/heads/side"))
             (File exists? (Str8 append %rf "/.git/refs/heads/loose"))
             (equal? (git-text-in %rf "rev-parse" "side") (git-text-in %rf "rev-parse" "loose"))))
```
---
    (#f #t #t)

### several revisions, a line each

```git
(def %rf (git-fixture-refs))
(write (equal? (git-text-in %rf "rev-parse" "HEAD" "v1" "HEAD:f.txt") (git-oracle-in %rf "rev-parse" "HEAD" "v1" "HEAD:f.txt")))
```
---
    #t

### a revision nothing answers to is refused in git's words

```git
(def %rf (git-fixture-refs))
(write (list (equal? (git-text-in %rf "rev-parse" "nosuch") (git-oracle-in %rf "rev-parse" "nosuch"))
             (first (git-text-in %rf "rev-parse" "HEAD~9"))
             (first (git-oracle-in %rf "rev-parse" "HEAD~9"))))
```
---
    (#t 128 128)

### --short: seven digits, or N, four at the least and forty at the most

```git
(def %rf (git-fixture-refs))
(def %short-same? (fn (_ . ops) (let ((x (apply git-text-in (pair %rf (pair "rev-parse" ops)))) (g (apply git-oracle-in (pair %rf (pair "rev-parse" ops))))) (do (Heap collect) (if (equal? x g) #t (list x g))))))
(write (list (%short-same? "--short" "HEAD") (%short-same? "--short=10" "v1") (%short-same? "--short=2" "HEAD:f.txt")
             (%short-same? "--short=50" "side") (%short-same? "--short=abc" "HEAD") (%short-same? "--short=4" "--short=9" "HEAD")
             (%short-same? "--short" (git-sha-in %rf "HEAD~1"))))
```
---
    (#t #t #t #t #t #t #t)

### --short longer while another object begins the same way, and packed

```git
(def %ab-d (let ((t (File temp "/tmp/x-git-ab-"))) (do (File close (first t)) (File unlink (rest t)) (File mkdir (rest t)) (rest t))))
; "blob 96" and "blob 262" both begin 59b7; "blob 296" and "blob 338" 7ead
(Proc run! (list "/bin/sh" "-c"
  (Str8 append "cd \"$0\" && git init -q . && for i in 96 262 296; do echo \"blob $i\" | git hash-object -w --stdin >/dev/null; done"
    " && git repack -a -d -q && echo 'blob 338' | git hash-object -w --stdin >/dev/null")
  %ab-d))
(def %ab-same? (fn (_ . ops) (let ((x (apply git-text-in (pair %ab-d (pair "rev-parse" ops)))) (g (apply git-oracle-in (pair %ab-d (pair "rev-parse" ops))))) (do (Heap collect) (if (equal? x g) #t (list x g))))))
(write (list (%ab-same? "--short=4" "59b7694626074f16f239909447fc9065314ce9bd")
             (%ab-same? "--short=4" "59b747f1fddbaa7c01e894e473b5ae533b666663")
             (%ab-same? "--short=4" "7ead4eb2dca604814501dd1780e5e822700bd1de")
             (%ab-same? "--short=4" "7ead89030abe6db7929b2650646f46d1d00dd01f")
             (rest (git-text-in %ab-d "rev-parse" "--short=4" "7ead89030abe6db7929b2650646f46d1d00dd01f"))))
```
---
    (#t #t #t #t "7ead8\n")

### --short wants one revision that is there

```git
(def %rf (git-fixture-refs))
(def %short-same? (fn (_ . ops) (let ((x (apply git-text-in (pair %rf (pair "rev-parse" ops)))) (g (apply git-oracle-in (pair %rf (pair "rev-parse" ops))))) (do (Heap collect) (if (equal? x g) #t (list x g))))))
(write (list (%short-same? "--short") (%short-same? "--short" "HEAD" "v1") (%short-same? "--short" "nosuch")
             (%short-same? "--short" "f.txt") (%short-same? "--short" "HEAD@{9}")
             (git-text-in %rf "rev-parse" "--short" "HEAD" "v1")))
```
---
    (#t #t #t #t #t (128 . "fatal: Needed a single revision\n"))

## cat-file through a revision

### a commit by its branch, a blob by its path

```git
(def %rf (git-fixture-refs))
(write (list (equal? (git-text-in %rf "cat-file" "-p" "main") (git-oracle-in %rf "cat-file" "-p" "main"))
             (git-text-in %rf "cat-file" "-p" "HEAD~1:f.txt")
             (git-text-in %rf "cat-file" "-p" "HEAD:f.txt")))
```
---
    (#t (0 . "hello\n") (0 . "hello\nmore\n"))

### a path the tree does not have is refused in git's words

```git
(def %rf (git-fixture-refs))
(write (list (git-text-in %rf "cat-file" "-p" "HEAD:nosuch") (git-oracle-in %rf "cat-file" "-p" "HEAD:nosuch")))
```
---
    ((128 . "fatal: path 'nosuch' does not exist in 'HEAD'\n") (128 . "fatal: path 'nosuch' does not exist in 'HEAD'\n"))
