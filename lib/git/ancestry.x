; # x-git -- git on x-lang
;
; ## lib/git/ancestry.x -- the merge base
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The merge bases of commits: the common ancestors no other common
; ancestor descends from, as merge (git/threeway), log's A...B and diff's
; A...B take them.

(module git/ancestry)

(import git/objects git-object-read git-object-text)

(import x/core/doors int-)

(def %member? (fn (_ s l) (List any? (fn (_ x) (str=? x s)) l)))

; A commit's parents and its commit time.
(def %commit-info
  (fn (_ gitdir sha)
    (def o (git-object-read gitdir sha))
    (if (or (null? o) (not (str=? (first o) "commit"))) (pair () 0)
      (let ((lines (Str8 split "\n" (git-object-text o))))
        (let ((header ((fn (self ls acc) (if (or (null? ls) (= (Str8 length (first ls)) 0)) (List reverse acc) (self (rest ls) (pair (first ls) acc)))) lines ())))
          (pair (List map (fn (_ l) (Str8 sub 7 40 l)) (List filter (fn (_ l) (Str8 starts? "parent " l)) header))
                (let ((c (List find (fn (_ l) (Str8 starts? "committer " l)) header)))
                  (if (null? c) 0
                    (let ((parts (Str8 split " " c)))
                      (%str->number (List ref (int- (List length parts) 2) parts) 10))))))))))

; Every commit a commit reaches through its parents, itself among them.
(def %ancestors
  (fn (_ gitdir sha)
    ((fn (self work seen)
       (match
         ((null? work) seen)
         ((%member? (first work) seen) (self (rest work) seen))
         (#t (self (List append (rest work) (first (%commit-info gitdir (first work)))) (pair (first work) seen)))))
     (list sha) ())))

; The merge bases of the commits as and commit b: the common ancestors no
; other common ancestor reaches, oldest first, as git's ort takes them.
(def %merge-bases
  (fn (_ gitdir as b)
    (def from-a (List flat-map (fn (_ a) (%ancestors gitdir a)) as))
    (def common (List filter (fn (_ c) (%member? c from-a)) (%ancestors gitdir b)))
    (def best
      (List filter
        (fn (_ c) (not (List any? (fn (_ d) (and (not (str=? d c)) (%member? c (%ancestors gitdir d)))) common)))
        common))
    (List sort (fn (_ x y) (< (rest (%commit-info gitdir x)) (rest (%commit-info gitdir y)))) best)))

(def git-merge-bases %merge-bases)

(provide git/ancestry git-merge-bases)
