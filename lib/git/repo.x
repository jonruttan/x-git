; # x-git -- git on x-lang
;
; ## lib/git/repo.x -- init, branch and tag
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A repository made (the .git layout git makes, the branch HEAD names
; given), and the refs under refs/heads and refs/tags listed, made and
; deleted, loose or packed.  The words are git's.

(module git/repo)

(import x/sys/opts Opts)
(import git/opts git-opts-parse)
(import x/sys/file File)
(import x/sys/posix Sys)
(import git/objects git-write-file!)
(import git/commands git-fatal git-no-repo git-unknown-option)
(import git/refs git-ref-read git-ref-names git-rev-parse git-commit-of)
(import git/config git-config-value)
(import git/reflog git-reflog-append! git-reflog-delete! git-reflog-entries)
(import git/ignore git-glob?)

(import x/core/doors int+ int-)

; --- init ---

(def git-init-options
  (Opts declare "git init" "[-q | --quiet] [-b <branch>] [<directory>]" ()
    (list
      (Opts flag "-q" "--quiet" "Print nothing but errors")
      (Opts arg "-b" "--initial-branch" "<branch>" "The name of the first branch; init.defaultBranch, else master, when not given"))))

(def %mkdir-p
  (fn (_ path) (unless (File exists? path) (File mkdir path))))

(def %core-config
  "[core]\n\trepositoryformatversion = 0\n\tfilemode = true\n\tbare = false\n\tlogallrefupdates = true\n")

; The .git layout made under dir, HEAD naming branch; answers whether it
; was there already (then nothing but the directories is touched).
(def git-init-layout!
  (fn (_ dir branch)
    (def g (Str8 append dir "/.git"))
    (def again? (File exists? g))
    (%mkdir-p dir)
    (%mkdir-p g)
    (List for-each (fn (_ d) (%mkdir-p (Str8 append g "/" d)))
      (list "objects" "objects/info" "objects/pack" "refs" "refs/heads" "refs/tags" "hooks" "info"))
    (unless again?
      (do (File write-all (Str8 append g "/HEAD") (Str8 append "ref: refs/heads/" branch "\n"))
          (File write-all (Str8 append g "/config") %core-config)
          (File write-all (Str8 append g "/description")
            "Unnamed repository; edit this file 'description' to name the repository.\n")))
    again?))

(def git-init
  (fn (_ wd gitdir ops)
    (def o (git-opts-parse git-init-options ops))
    (def operands (Opts operands o))
    (match
      ((Opts help? git-init-options ops) (list (lit out) (Opts usage git-init-options) 0))
      ((not (null? (Opts unknown o))) (git-unknown-option (Opts unknown o) (Opts usage git-init-options)))
      (#t
        (let ((dir (if (null? operands) wd
                     (if (Str8 starts? "/" (first operands)) (first operands) (Str8 append wd "/" (first operands))))))
          (let ((again? (git-init-layout! dir (Opts value o "-b" (or (git-config-value gitdir "init.defaultBranch") "master")))))
            (list (lit out) (if (Opts on? o "-q") ""
              (Str8 append (if again? "Reinitialized existing" "Initialized empty") " Git repository in " dir "/.git/\n"))
              0)))))))

; --- branch and tag ---

; The refs under a prefix, by name, as git/refs lists them.
(def %refs-under (fn (_ gitdir prefix) (git-ref-names gitdir prefix)))

; A packed ref's line taken out of packed-refs, its peeled line too.
(def %unpack-ref!
  (fn (_ gitdir full)
    (def path (Str8 append gitdir "/packed-refs"))
    (when (File exists? path)
      (let ((lines (Str8 split "\n" (File read-all path))))
        (let ((kept
                ((fn (self ls drop-peel acc)
                   (match
                     ((null? ls) (List reverse acc))
                     ((and drop-peel (Str8 starts? "^" (first ls))) (self (rest ls) #f acc))
                     ((and (> (Str8 length (first ls)) 41) (str=? (Str8 sub 41 (int- (Str8 length (first ls)) 41) (first ls)) full))
                       (self (rest ls) #t acc))
                     (#t (self (rest ls) #f (pair (first ls) acc)))))
                 lines #f ())))
          (File write-all path (Str8 join "\n" kept)))))))

(def %current-branch
  (fn (_ gitdir)
    (def head (Str8 trim (File read-all (Str8 append gitdir "/HEAD"))))
    (if (Str8 starts? "ref: refs/heads/" head) (Str8 sub 16 (int- (Str8 length head) 16) head) ())))

; A detached HEAD as branch lists it, from the last checkout in HEAD's
; log ("checkout: moving from A to B"): "(HEAD detached at B)" while
; HEAD is still where that checkout left it, "from" once it has moved.
; B is named as git names it: a tag or a remote-tracking branch shortly,
; another ref by its full name, else the commit's seven digits.  "(no
; branch)" when no checkout is logged.
(def %detached-line
  (fn (_ gitdir sha)
    (def moved
      (List find (fn (_ e) (Str8 starts? "checkout: moving from " (first (rest (rest (rest e))))))
        (git-reflog-entries gitdir "HEAD")))
    (if (null? moved) "(no branch)"
      (let ((m (first (rest (rest (rest moved))))) (noid (first (rest moved))))
        (let ((to (Str8 sub (int+ (Str8 index-of " to " m) 4) (int- (Str8 length m) (int+ (Str8 index-of " to " m) 4)) m)))
          (let ((refs (List filter (fn (_ c) (not (null? (git-ref-read gitdir c))))
                        (List append (if (Str8 starts? "refs/" to) (list to) ())
                          (list (Str8 append "refs/" to) (Str8 append "refs/tags/" to)
                                (Str8 append "refs/heads/" to) (Str8 append "refs/remotes/" to))))))
            (let ((name
                    (if (and (= (List length refs) 1) (str=? (or (git-commit-of gitdir (first refs)) "") noid))
                      (let ((r (first refs)))
                        (match
                          ((Str8 starts? "refs/tags/" r) (Str8 sub 10 (int- (Str8 length r) 10) r))
                          ((Str8 starts? "refs/remotes/" r) (Str8 sub 13 (int- (Str8 length r) 13) r))
                          (#t r)))
                      (Str8 sub 0 7 noid))))
              (Str8 append "(HEAD detached " (if (str=? sha noid) "at " "from ") name ")"))))))))

; Does a --list pattern take the name?  A glob, `*` across slashes.
(def %listed?
  (fn (_ patterns name)
    (or (null? patterns) (List any? (fn (_ p) (git-glob? p name)) patterns))))

; The branches, those a pattern takes when there are patterns: the one
; HEAD is on starred, and a detached HEAD first, matched as "HEAD".
(def %branch-list
  (fn (_ gitdir patterns)
    (def current (%current-branch gitdir))
    (def head (Str8 trim (File read-all (Str8 append gitdir "/HEAD"))))
    (list (lit out)
      (Str8 append
        (if (and (null? current) (%listed? patterns "HEAD") (not (null? (git-commit-of gitdir head))))
          (Str8 append "* " (%detached-line gitdir head) "\n") "")
        (Str8 join ""
          (List map (fn (_ n) (Str8 append (if (and (not (null? current)) (str=? current n)) "* " "  ") n "\n"))
            (List filter (fn (_ n) (%listed? patterns n)) (%refs-under gitdir "refs/heads/")))))
      0)))

; A ref made at a revision's object, or deleted; the list of them when
; nothing is named.  kind is "branch" or "tag", prefix its directory.
(def %ref-command
  (fn (_ gitdir kind prefix usage o)
    (def operands (Opts operands o))
    (def current (%current-branch gitdir))
    (match
      ((Opts on? o "-d")
        (if (null? operands) (list (lit err) (Str8 append "fatal: " kind " name required\n") 128)
          (let ((name (first operands)))
            (let ((full (Str8 append prefix name)))
             (let ((sha (git-ref-read gitdir full)))
              (match
                ((null? sha)
                  (list (lit err)
                    (if (str=? kind "branch")
                      (Str8 append "error: branch '" name "' not found.\n")
                      (Str8 append "error: tag '" name "' not found.\n"))
                    1))
                ((and (str=? kind "branch") (not (null? current)) (str=? current name))
                  (list (lit err) (Str8 append "error: cannot delete branch '" name "' used by worktree\n") 1))
                (#t
                  (do (when (File exists? (Str8 append gitdir "/" full)) (File unlink (Str8 append gitdir "/" full)))
                      (%unpack-ref! gitdir full)
                      (git-reflog-delete! gitdir full)
                      (list (lit out)
                        (if (str=? kind "branch")
                          (Str8 append "Deleted branch " name " (was " (Str8 sub 0 7 sha) ").\n")
                          (Str8 append "Deleted tag '" name "' (was " (Str8 sub 0 7 sha) ")\n"))
                        0)))))))))
      ((null? operands)
        (list (lit out) (Str8 join "" (List map (fn (_ n) (Str8 append n "\n")) (%refs-under gitdir prefix))) 0))
      (#t
        (let ((name (first operands))
              (start (if (null? (rest operands)) "HEAD" (first (rest operands)))))
          (let ((sha (if (str=? kind "branch") (git-commit-of gitdir start) (git-rev-parse gitdir start))))
            (match
              ((not (null? (git-ref-read gitdir (Str8 append prefix name))))
                (git-fatal (Str8 append (if (str=? kind "branch") "a branch named '" "tag '") name "' already exists")))
              ((null? sha)
                (git-fatal (Str8 append "not a valid object name: '" start "'")))
              (#t
                (do (git-write-file! (Str8 append gitdir "/" prefix name) (Str8 append sha "\n") 41)
                    (when (str=? kind "branch")
                      (git-reflog-append! gitdir (Str8 append prefix name) () sha
                        ; with no start point, git names the branch HEAD is on
                        (Str8 append "branch: Created from " (if (and (null? (rest operands)) (not (null? current))) current start))))
                    (list (lit out) "" 0))))))))))

(def git-branch-options
  (Opts declare "git branch" "[-d] [<branch> [<start-point>]] | (-l | --list) [<pattern>...]" ()
    (list (Opts flag "-d" "--delete" "Delete the branch")
          (Opts flag "-l" "--list" "List the branches, those a pattern matches"))))

(def git-branch
  (fn (_ wd gitdir ops)
    (def o (git-opts-parse git-branch-options ops))
    (match
      ((Opts help? git-branch-options ops) (list (lit out) (Opts usage git-branch-options) 0))
      ((not (null? (Opts unknown o))) (git-unknown-option (Opts unknown o) (Opts usage git-branch-options)))
      ((null? gitdir) (git-no-repo))
      ((and (Opts on? o "--list") (Opts on? o "-d")) (list (lit err) (Opts usage git-branch-options) 129))
      ((or (Opts on? o "--list") (and (null? (Opts operands o)) (not (Opts on? o "-d"))))
        (%branch-list gitdir (Opts operands o)))
      (#t (%ref-command gitdir "branch" "refs/heads/" (Opts usage git-branch-options) o)))))

(def git-tag-options
  (Opts declare "git tag" "[-d] [<tag> [<object>]]" ()
    (list (Opts flag "-d" "--delete" "Delete the tag"))))

(def git-tag
  (fn (_ wd gitdir ops)
    (def o (git-opts-parse git-tag-options ops))
    (match
      ((Opts help? git-tag-options ops) (list (lit out) (Opts usage git-tag-options) 0))
      ((not (null? (Opts unknown o))) (git-unknown-option (Opts unknown o) (Opts usage git-tag-options)))
      ((null? gitdir) (git-no-repo))
      (#t (%ref-command gitdir "tag" "refs/tags/" (Opts usage git-tag-options) o)))))

; The names under a refs prefix, for clone.
(def git-refs-under
  (fn (_ gitdir prefix) (%refs-under gitdir prefix)))

; A ref's line, and its peeled line, taken out of packed-refs.
(def git-unpack-ref! (fn (_ gitdir full) (%unpack-ref! gitdir full)))

(provide git/repo git-init git-init-options git-init-layout! git-refs-under git-unpack-ref!
  git-branch git-branch-options git-tag git-tag-options)
