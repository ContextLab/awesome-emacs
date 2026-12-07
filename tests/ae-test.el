;;; ae-test.el --- tests for the awesome-emacs configuration -*- lexical-binding: t -*-

;; Run with tests/run.sh, which installs the configuration into a
;; temporary directory and loads it before this file.  Everything here
;; uses the real configuration, real files and the real aspell.

(require 'ert)
(require 'seq)

(defvar ae-test-dir (make-temp-file "ae-test-" t)
  "Scratch directory for files the tests create.")

(defun ae-test-file (name &optional text)
  "Create NAME in the test directory holding TEXT and return its path."
  (let ((path (expand-file-name name ae-test-dir)))
    (with-temp-file path (insert (or text "")))
    path))

(defmacro ae-test-with-file (spec &rest body)
  "Visit a real file, run BODY in its buffer, then kill the buffer.
SPEC is (NAME [TEXT])."
  (declare (indent 1))
  `(let ((buffer (find-file-noselect (ae-test-file ,@spec))))
     (unwind-protect (with-current-buffer buffer ,@body)
       (with-current-buffer buffer (set-buffer-modified-p nil))
       (kill-buffer buffer))))

(ert-deftest ae-test-mac-shortcuts ()
  (dolist (case '(("s-c" . kill-ring-save) ("s-v" . yank) ("s-x" . kill-region)
                  ("s-z" . undo-only) ("s-Z" . undo-redo)
                  ("s-a" . mark-whole-buffer) ("s-s" . ae-save)
                  ("s-o" . ae-open-file) ("s-n" . ae-new-document)
                  ("s-w" . ae-close-tab) ("s-f" . isearch-forward)
                  ("s-;" . ispell-buffer)))
    (should (eq (key-binding (kbd (car case))) (cdr case))))
  (should (eq ns-command-modifier 'super))
  (should (eq ns-alternate-modifier 'meta)))

(ert-deftest ae-test-modes-by-file-type ()
  (dolist (case '(("a.txt" text-mode) ("a.md" markdown-mode)
                  ("a.tex" LaTeX-mode TeX-mode latex-mode)
                  ("a.bib" bibtex-mode) ("a.yml" yaml-mode)
                  ("a.yaml" yaml-mode) ("a.m" octave-mode)
                  ("a.json" js-json-mode json-mode json-ts-mode)
                  ("a.toml" conf-toml-mode toml-ts-mode)
                  ("a.sh" sh-mode bash-ts-mode)
                  ("a.html" html-mode mhtml-mode) ("a.css" css-mode)))
    (ae-test-with-file ((car case))
      (should (apply #'derived-mode-p (cdr case))))))

(ert-deftest ae-test-prose-is-wrapped-and-centered ()
  (ae-test-with-file ("prose.txt" "Some text.")
    (should visual-line-mode)
    (should visual-fill-column-mode)
    (should (= visual-fill-column-width ae-prose-width))))

(ert-deftest ae-test-latex-and-code-get-line-numbers ()
  (ae-test-with-file ("paper.tex" "\\section{Methods}\n")
    (should display-line-numbers-mode)
    (should-not (bound-and-true-p visual-fill-column-mode)))
  (ae-test-with-file ("script.sh" "echo hi\n")
    (should display-line-numbers-mode)))

(ert-deftest ae-test-latex-builds-with-latexmk ()
  (ae-test-with-file ("build.tex" "\\documentclass{article}\n")
    (should (equal TeX-command-default "LaTeXMk"))
    (should (assoc "LaTeXMk" TeX-command-list))
    (should (bound-and-true-p reftex-mode))
    ;; LaTeX buffers add no toolbar buttons of their own.
    (should-not (lookup-key (current-local-map) [tool-bar]))
    (should-not (local-variable-p 'tool-bar-map))
    (should-not font-latex-fontify-script)
    (should (eq (key-binding (kbd "s-b")) 'ae-latex-build)))
  (should inhibit-startup-buffer-menu)
  (should (memq 'delete-other-windows window-setup-hook)))

(ert-deftest ae-test-spell-check-buffer-is-the-spell-command ()
  ;; The toolbar button, Cmd-; and the Tools menu all run ispell-buffer.
  (should (eq (nth 2 (assq 'spell ae-tool-bar-items)) 'ispell-buffer))
  (let ((item (lookup-key global-map [menu-bar tools spell ispell-buffer])))
    (should (eq (if (consp item) (nth 2 item) item) 'ispell-buffer))))

(ert-deftest ae-test-aspell-finds-a-misspelling ()
  (should (executable-find ispell-program-name))
  (with-temp-buffer
    (insert "the suplementary panel\n")
    (call-process-region (point-min) (point-max) ispell-program-name
                         t t nil "list" "--lang=en_US")
    (should (equal (split-string (buffer-string) "\n" t)
                   '("suplementary")))))

(ert-deftest ae-test-spell-as-you-type-is-on-by-default ()
  (should (eq (default-toplevel-value 'ae-spell-as-you-type) t))
  (ae-test-with-file ("typed.txt" "the suplementary panel")
    (should (bound-and-true-p flyspell-mode))
    ;; The real checker marks the misspelled word, and only that word.
    (flyspell-buffer)
    (let ((marked (seq-filter #'flyspell-overlay-p
                              (overlays-in (point-min) (point-max)))))
      (should (= (length marked) 1))
      (should (equal (buffer-substring (overlay-start (car marked))
                                       (overlay-end (car marked)))
                     "suplementary"))))
  ;; Right-click on a marked word offers corrections.
  (should (eq (lookup-key flyspell-mouse-map [down-mouse-3])
              'flyspell-correct-word))
  (ae-test-with-file ("paper2.tex" "\\section{Methods}\n")
    (should (bound-and-true-p flyspell-mode))))

(ert-deftest ae-test-spell-as-you-type-can-be-turned-off ()
  (let ((ae-spell-as-you-type nil))
    (ae-test-with-file ("quiet.txt" "word")
      (should-not (bound-and-true-p flyspell-mode)))))

(ert-deftest ae-test-scratch-is-kept-between-sessions ()
  (let ((ae-scratch-file (ae-test-file "scratch.txt" "kept text\n"))
        (ae--scratch-restored nil))
    ;; Nothing is written before the saved text has been loaded.
    (with-current-buffer (get-buffer-create "*scratch*")
      (erase-buffer))
    (ae-scratch-save)
    (should (equal (with-temp-buffer (insert-file-contents ae-scratch-file)
                                     (buffer-string))
                   "kept text\n"))
    (ae-scratch-restore)
    (with-current-buffer "*scratch*"
      (should (equal (buffer-string) "kept text\n"))
      (goto-char (point-max))
      (insert "more\n"))
    (ae-scratch-save)
    (should (equal (with-temp-buffer (insert-file-contents ae-scratch-file)
                                     (buffer-string))
                   "kept text\nmore\n"))))

(ert-deftest ae-test-display-name-drops-asterisks ()
  (should (equal (ae-display-name (get-buffer-create "*scratch*")) "scratch"))
  (ae-test-with-file ("named.txt")
    (should (equal (ae-display-name) "named.txt"))))

(ert-deftest ae-test-tabs-list-documents-in-opening-order ()
  (let* ((one (find-file-noselect (ae-test-file "one.txt")))
         (two (find-file-noselect (ae-test-file "two.txt")))
         (help (get-buffer-create "*ae-test-help*")))
    (unwind-protect
        (progn
          (with-current-buffer one
            (let ((tabs (ae-tab-buffers)))
              (should (memq one tabs))
              (should (memq two tabs))
              (should (memq (get-buffer "*scratch*") tabs))
              (should-not (memq help tabs))
              (should (< (seq-position tabs one) (seq-position tabs two)))))
          ;; Selecting the later document does not reorder the tabs.
          (with-current-buffer two
            (let ((tabs (ae-tab-buffers)))
              (should (< (seq-position tabs one) (seq-position tabs two)))))
          ;; A buffer that is not a document gets a tab only while current.
          (with-current-buffer help
            (should (eq (car (last (ae-tab-buffers))) help))))
      (kill-buffer one) (kill-buffer two) (kill-buffer help))))

(ert-deftest ae-test-closing-a-tab ()
  (let ((doc (find-file-noselect (ae-test-file "close-me.txt"))))
    (ae-close-buffer doc)
    (should-not (buffer-live-p doc)))
  (let ((scratch (get-buffer-create "*scratch*")))
    (ae-close-buffer scratch)
    (should (buffer-live-p scratch))))

(ert-deftest ae-test-new-document ()
  (let ((buffer (save-window-excursion (ae-new-document))))
    (unwind-protect
        (with-current-buffer buffer
          (should (string-prefix-p "untitled" (buffer-name)))
          (should (derived-mode-p 'text-mode))
          (should buffer-offer-save)
          (should (ae-document-buffer-p buffer)))
      (kill-buffer buffer))))

(ert-deftest ae-test-appearance-switches-theme-and-colors ()
  (let ((start ae-appearance))
    (unwind-protect
        (dolist (case '((dark modus-vivendi "#1c1d21" "#16171a")
                        (light modus-operandi "#ffffff" "#eff1f3")))
          (ae-apply-appearance (nth 0 case))
          (should (eq ae-appearance (nth 0 case)))
          (should (equal custom-enabled-themes (list (nth 1 case))))
          (should (equal (ae-color 'bg) (nth 2 case)))
          (should (equal (face-attribute 'mode-line :background)
                         (nth 3 case)))
          (should (equal (face-attribute 'tab-line-tab-current :background)
                         (nth 2 case)))
          (should (equal (face-attribute 'tab-line :family) ae-ui-font))
          (should (equal (face-attribute 'cursor :background)
                         (ae-color 'accent))))
      (ae-apply-appearance start))))

(ert-deftest ae-test-latex-buttons-show-only-in-latex ()
  (let ((visible (lambda (name)
                   ;; The raw entry is (NAME menu-item LABEL COMMAND . PROPS).
                   (let ((entry (assq name (cdr tool-bar-map))))
                     (should entry)
                     (eval (plist-get (nthcdr 4 entry) :visible) t)))))
    (ae-test-with-file ("buttons.tex" "\\documentclass{article}\n")
      (dolist (name '(sep-4 build view))
        (should (funcall visible name))))
    (ae-test-with-file ("buttons.txt" "text")
      (dolist (name '(sep-4 build view))
        (should-not (funcall visible name))))))

(ert-deftest ae-test-info-keeps-the-one-toolbar ()
  ;; Info ships a toolbar of its own; ours stays in place.
  (with-temp-buffer
    (Info-mode)
    (should-not (local-variable-p 'tool-bar-map))
    (should-not (lookup-key (current-local-map) [tool-bar]))))

(defun ae-test-build-processes ()
  "Return the live processes of the LaTeX build started by the test."
  (seq-filter (lambda (process)
                (and (process-live-p process)
                     (buffer-live-p (process-buffer process))
                     (string-match-p "real"
                                     (buffer-name (process-buffer process)))))
              (process-list)))

(ert-deftest ae-test-latex-build-makes-a-pdf ()
  (skip-unless (and (executable-find "latexmk") (executable-find "pdflatex")))
  (let* ((tex (ae-test-file "real.tex" "\\documentclass{article}\n\\begin{document}\nHello.\n\\end{document}\n"))
         (pdf (concat (file-name-sans-extension tex) ".pdf"))
         (buffer (find-file-noselect tex)))
    (unwind-protect
        (with-current-buffer buffer
          (ae-latex-build)
          (let ((tries 0))
            (while (and (< tries 600)
                        (or (not (file-exists-p pdf))
                            (< (file-attribute-size (file-attributes pdf))
                               1000)
                            (ae-test-build-processes)))
              (accept-process-output nil 0.2)
              (setq tries (1+ tries))))
          (should (file-exists-p pdf))
          (should (> (file-attribute-size (file-attributes pdf)) 1000)))
      (let ((kill-buffer-query-functions nil))
        (mapc #'delete-process (ae-test-build-processes))
        (dolist (b (buffer-list))
          (when (string-match-p "real" (buffer-name b))
            (with-current-buffer b (set-buffer-modified-p nil))
            (kill-buffer b)))))))

(ert-deftest ae-test-toolbar-icons ()
  (should (= (length (cdr tool-bar-map)) (length ae-tool-bar-items)))
  (dolist (item ae-tool-bar-items)
    (when (nth 2 item)
      (should (commandp (nth 2 item)))
      ;; The image asks for a transparent background.
      (let ((image (ae-icon-image (car item))))
        (should (eq (plist-get (cdr image) :type) 'svg))
        (should (eq (plist-get (cdr image) :mask) 'heuristic))
        (should (equal (plist-get (cdr image) :background) (ae-color 'bg))))
      (let ((svg (ae-icon-svg (car item))))
        (should (string-search (ae-color 'icon) svg))
        (with-temp-buffer
          (insert svg)
          (let ((tree (libxml-parse-xml-region (point-min) (point-max))))
            (should (eq (car tree) 'svg))
            (should (> (length (cddr tree)) 0))))))))

;;; ae-test.el ends here
