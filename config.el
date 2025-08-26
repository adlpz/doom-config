;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.

;; My org-mode and journal directory
(setq org-directory "~/org"
      org-journal-dir (expand-file-name "journal/" org-directory))

(defun my/org--days (yyyy-mm-dd)
  "Convert YYYY-MM-DD to day number (like time-to-days)."
  (when yyyy-mm-dd
    (time-to-days (apply #'encode-time
                         (parse-time-string (concat yyyy-mm-dd " 00:00:00"))))))

;; DEBUG a journal buffer
(defun my/org-journal-debug ()
  (interactive)
  (message "journal-dir=%s | buf=%s | in-journal? %s"
           (when (boundp 'org-journal-dir) (file-truename (file-name-as-directory org-journal-dir)))
           (and buffer-file-name (file-truename buffer-file-name))
           (if (my/org-journal-in-journal-p) "yes" "no")))

;; Bind [SPC n j c] to manual carryover
(map! :leader
      :desc "Manual journal carryover"
      "n j c"
      (cmd! (require 'org-journal)
            (call-interactively 'org-journal--carryover)))

;; Carryover handler: mark originals as POSTPONED
(defun my/org-journal-postpone-old-carryover (entries)
  "Flip TODO/DOING → POSTPONED in *source* regions that were carried.
Handles both ((BEG END) …) and ((BEG (END . TEXT)) …) shapes and edits bottom-up."
  (save-excursion
    (let ((inhibit-read-only t))
      ;; Normalize to list of (BEG . END) markers and sort descending by BEG.
      (let* ((regions
              (mapcar (lambda (e)
                        (let* ((beg (car e))
                               (end-spec (cadr e))
                               (end (if (consp end-spec) (car end-spec) end-spec)))
                          (cons (copy-marker beg) (copy-marker end))))
                      entries))
             (regions (sort regions (lambda (a b) (> (car a) (car b))))))
        (dolist (r regions)
          (let ((beg (car r)) (end (cdr r)))
            (save-restriction
              (narrow-to-region beg end)
              (goto-char (point-min))
              (while (re-search-forward org-heading-regexp nil t)
                (let ((st (org-get-todo-state)))
                  (when (or (string= st "TODO") (string= st "DOING"))
                    (org-todo "POSTPONED")))))))))))

;; Configure org-journal
(use-package! org-journal
  :after org
  :init
  (setq org-journal-date-prefix "#+title: "
        org-journal-file-type 'daily
        org-journal-file-format "%Y-%m-%d.org"
        org-journal-date-format "%Y-%m-%d"
        org-journal-time-format "(%H:%M)"
        org-journal-enable-agenda-integration t
        org-journal-find-file 'find-file)
  :config
  (setq org-journal-carryover-items "TODO=\"TODO\"|TODO=\"DOING\""
        org-journal-handle-old-carryover #'my/org-journal-postpone-old-carryover
        org-journal-file-header ":PROPERTIES:\n:ID: %Y-%m-%d\n:END:\n#+title: %Y-%m-%d\n#+startup: show2levels\n\n* Morning\n\n* Day log\n")
)

;; Make sure agenda scans the journal
(after! org
  (setq org-agenda-files (list org-journal-dir)))

;; Custom TODO states and fast switching between dem
(after! org
  (setq org-todo-keywords
        '((sequence
           "TODO(t)" "DOING(i)" "|" "DONE(d)"
           "POSTPONED(p)" "CANCELLED(c)"))
        org-todo-keyword-faces
        '(("TODO" . +org-todo-active)
          ("DOING" . +org-todo-onhold)
          ("POSTPONED" . warning)
          ("CANCELLED" . shadow)))

  ;; Log state changes in a drawer, time on DONE
  (setq org-log-into-drawer t
        org-log-done 'time
        org-log-reschedule 'note
        org-log-redeadline 'note))

;; Custom config for org-agenda
(after! org-agenda
  (setq org-agenda-span 'day
        org-agenda-start-on-weekday nil
        org-agenda-start-day "0d"
        org-agenda-skip-deadline-prewarning-if-scheduled t
        org-agenda-skip-scheduled-if-deadline-is-shown t
        org-agenda-show-all-dates t)

  ;; Custom command: day view + global todo list
  (setq org-agenda-custom-commands
        '(("d" "Daily + All TODOs"
           ((agenda "")
            (alltodo ""))))))  ;; No timestamp required

;; [SPC n j o] will open the current day note without adding a timestamp
(map! :leader :desc "Open today's journal (no new entry)"
      "n j o" #'org-journal-open-current-journal-file)



;;; Robust “stamp Day log subtree on save” — uses SCHEDULED:

(defvar my/org-daylog-headings '("Day log" "Day Log" "Log del día" "Diario" "Bitácora"))

(defun my/org-journal--in-journal-p ()
  (and buffer-file-name
       (boundp 'org-journal-dir)
       (string-prefix-p (file-truename org-journal-dir)
                        (file-truename buffer-file-name))))

(defun my/org-journal--date-from-filename ()
  (let ((base (and buffer-file-name (file-name-base buffer-file-name))))
    (if (and base (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\'" base))
        base
      (format-time-string "%Y-%m-%d"))))

(defun my/org-headline-dated-p ()
  "Return non-nil if current headline already has any date:
SCHEDULED, DEADLINE or an active <YYYY-MM-DD> in title."
  (let ((sched (org-get-scheduled-time (point)))
        (dead  (org-get-deadline-time (point))))
    (or sched dead
        (let* ((raw (save-excursion
                      (org-back-to-heading t)
                      (buffer-substring (line-beginning-position)
                                        (line-end-position)))))
          (string-match-p "<[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}[^>]*>" raw)))))

(defun my/org-subtree-stamp-with-date (&optional day-str)
  "SCHEDULE all TODO/DOING/POSTPONED in subtree to DAY-STR (YYYY-MM-DD) if undated.
Falls back to today if DAY-STR nil."
  (interactive)
  (let* ((day  (or day-str (format-time-string "%Y-%m-%d")))
         (time (apply #'encode-time (parse-time-string (concat day " 00:00"))))
         (end  (save-excursion (org-end-of-subtree t t))))
    (save-excursion
      (org-back-to-heading t)
      (while (< (point) end)
        (when (org-at-heading-p)
          (let ((state (org-get-todo-state)))
            (when (and state (member state '("TODO" "DOING" "POSTPONED"))
                       (not (my/org-headline-dated-p)))
              ;; Prefer SCHEDULED: — reliable & agenda-friendly
              (org-schedule nil time))))
        (forward-line 1)))))

(defun my/org--goto-any-heading (titles)
  (save-excursion
    (goto-char (point-min))
    (catch 'done
      (dolist (title titles)
        (let ((pos (org-find-exact-headline-in-buffer title)))
          (when pos (goto-char pos) (throw 'done (point)))))
      nil)))

(defun my/org-stamp-daylog-subtree-on-save ()
  "If journaling file, schedule undated Day log tasks to the file’s date."
  (when (my/org-journal--in-journal-p)
    (save-excursion
      (save-restriction
        (widen)
        (let ((pos (my/org--goto-any-heading my/org-daylog-headings)))
          (when pos
            (goto-char pos)
            (my/org-subtree-stamp-with-date (my/org-journal--date-from-filename))))))))

;; Hook: only in journal buffers
;;(add-hook 'org-mode-hook
  ;;(defun my/org-enable-daylog-autostamp ()
    ;;(when (my/org-journal--in-journal-p)
      ;;(add-hook 'before-save-hook #'my/org-stamp-daylog-subtree-on-save nil t))))

;; Claude code integration
(use-package! claude-code-ide
  :config (claude-code-ide-emacs-tools-setup))

(map! :leader :desc "Open Claude Code IDE menu"
      "d c c" #'claude-code-ide-menu)

;; Configure org-roam
(use-package! org-roam
  :after org
  :config
  (setq org-roam-directory (file-truename "~/org"))
  (org-roam-db-autosync-mode))
