;;; init.el --- awesome-emacs: Emacs that behaves like a Mac app -*- lexical-binding: t -*-

;; Part of awesome-emacs (https://github.com/ContextLab/awesome-emacs).
;; This file is replaced on every install.  Put your own settings in
;; user.el, next to this file; it is loaded last and never overwritten.

;;; Code:

(defconst ae-version "1.0.0" "Version of the awesome-emacs configuration.")

(defgroup awesome-emacs nil
  "Emacs that behaves like a Mac app."
  :group 'environment
  :prefix "ae-")

(defcustom ae-spell-as-you-type t
  "Non-nil underlines misspelled words while typing in prose buffers.
Right-click an underlined word for suggestions.  Spell-Check Buffer
(Cmd-;) walks through the whole document either way."
  :type 'boolean)

(defcustom ae-prose-width 84
  "Width in columns of the centered text column in prose buffers."
  :type 'integer)

;;; ---------------------------------------------------------------------
;;; Paths: an app started from the Dock does not get the shell's PATH.
;;; ---------------------------------------------------------------------
(dolist (dir '("/usr/local/bin" "/Library/TeX/texbin" "/opt/homebrew/bin"))
  (when (file-directory-p dir)
    (add-to-list 'exec-path dir)
    (unless (member dir (split-string (or (getenv "PATH") "") ":"))
      (setenv "PATH" (concat dir ":" (getenv "PATH"))))))

(setq custom-file (locate-user-emacs-file "custom.el"))
(load custom-file 'noerror 'nomessage)

;;; ---------------------------------------------------------------------
;;; Packages
;;; ---------------------------------------------------------------------
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(when noninteractive (package-initialize))
(require 'use-package)
(setq use-package-always-ensure t)

(use-package markdown-mode
  :mode ("\\.md\\'" . markdown-mode))
(use-package yaml-mode)
(use-package visual-fill-column
  :config
  (setq-default visual-fill-column-center-text t))
(use-package nerd-icons)                 ; needs the "Symbols Nerd Font"
(use-package nerd-icons-dired
  :hook (dired-mode . nerd-icons-dired-mode))

;; LaTeX (AUCTeX), compiled with latexmk, cross-references via RefTeX.
(use-package tex
  :ensure auctex
  :defer t
  :config
  (setq TeX-parse-self t
        TeX-PDF-mode t
        LaTeX-enable-toolbar nil         ; keep the one toolbar defined below
        reftex-plug-into-AUCTeX t)
  (setq-default TeX-master t)
  (add-hook 'LaTeX-mode-hook #'reftex-mode)
  (add-hook 'LaTeX-mode-hook #'LaTeX-math-mode)
  (add-hook 'LaTeX-mode-hook
            (lambda () (setq-local TeX-command-default "LaTeXMk"))))

;; json, html, css, sh, toml and bib are covered by Emacs itself.
;; MATLAB .m files open in Octave mode.
(add-to-list 'auto-mode-alist '("\\.m\\'" . octave-mode))

;;; ---------------------------------------------------------------------
;;; Names: buffers such as *scratch* are shown without the asterisks.
;;; ---------------------------------------------------------------------
(defun ae-display-name (&optional buffer)
  "Return the name of BUFFER (default: current) as shown in the interface."
  (string-trim (buffer-name buffer) "\\*" "\\*"))

(setq frame-title-format '(:eval (ae-display-name))
      ns-use-proxy-icon nil)

;;; ---------------------------------------------------------------------
;;; Mac keyboard: Command is the shortcut key, Option is Meta.
;;; ---------------------------------------------------------------------
(setq ns-command-modifier 'super
      ns-alternate-modifier 'meta
      ns-right-alternate-modifier 'none  ; right Option types accents
      ns-pop-up-frames nil               ; Finder-opened files become tabs
      use-dialog-box t
      use-file-dialog t)

(defun ae--with-native-panel (command)
  "Call COMMAND so that it shows the native macOS file panel."
  (let ((last-nonmenu-event nil)
        (use-dialog-box t)
        (use-file-dialog t))
    (call-interactively command)))

(defun ae-open-file ()
  "Open a file with the macOS Open panel."
  (interactive)
  (ae--with-native-panel #'find-file))

(defun ae-save-as ()
  "Save the buffer under a new name with the macOS Save panel."
  (interactive)
  (ae--with-native-panel #'write-file))

(defun ae-save ()
  "Save the buffer; an untitled one asks for a name with the Save panel."
  (interactive)
  (if (buffer-file-name) (save-buffer) (ae-save-as)))

(defun ae-new-document ()
  "Open a new, empty, untitled text document in a new tab."
  (interactive)
  (let ((buffer (generate-new-buffer "untitled")))
    (switch-to-buffer buffer)
    (text-mode)
    (setq buffer-offer-save t)
    (ae--register-tab buffer)
    buffer))

;;; ---------------------------------------------------------------------
;;; Tabs: one per open document, in the order the documents were opened.
;;; ---------------------------------------------------------------------
(defvar ae--tab-order nil
  "Document buffers in the order their tabs appear.")

(defun ae-document-buffer-p (buffer)
  "Return non-nil if BUFFER is a document that gets a tab."
  (and (buffer-live-p buffer)
       (or (buffer-file-name buffer)
           (equal (buffer-name buffer) "*scratch*")
           (buffer-local-value 'buffer-offer-save buffer))))

(defun ae--register-tab (&optional buffer)
  "Give BUFFER (default: current) the last tab if it is a new document."
  (let ((buffer (or buffer (current-buffer))))
    (when (and (ae-document-buffer-p buffer)
               (not (memq buffer ae--tab-order)))
      (setq ae--tab-order (append ae--tab-order (list buffer))))))

;; Files are registered as they are opened, which fixes their order.
(add-hook 'find-file-hook #'ae--register-tab)

(defun ae-tab-buffers ()
  "Return the buffers shown as tabs.
Documents keep the order in which they were opened.  A buffer that is
not a document (help, messages) gets a tab only while it is displayed."
  (setq ae--tab-order (seq-filter #'ae-document-buffer-p ae--tab-order))
  ;; Documents that appeared some other way (the scratch buffer, a buffer
  ;; saved to a file) are added behind the registered ones.
  (mapc #'ae--register-tab (reverse (buffer-list)))
  (if (or (memq (current-buffer) ae--tab-order)
          (string-prefix-p " " (buffer-name)))   ; internal buffers: no tab
      ae--tab-order
    (append ae--tab-order (list (current-buffer)))))

(defun ae-close-buffer (buffer)
  "Close the document in BUFFER and show the tab next to it.
The scratch buffer cannot be closed."
  (if (equal (buffer-name buffer) "*scratch*")
      (message "The scratch buffer stays open")
    (let* ((tabs (with-current-buffer buffer (ae-tab-buffers)))
           (tail (cdr (memq buffer tabs)))
           (next (or (car tail)
                     (car (last (seq-take-while
                                 (lambda (b) (not (eq b buffer))) tabs)))))
           (shown (eq buffer (window-buffer))))
      (when (kill-buffer buffer)
        (when (and shown (buffer-live-p next))
          (switch-to-buffer next))))))

(defun ae-close-tab ()
  "Close the current document."
  (interactive)
  (ae-close-buffer (current-buffer)))

(setq tab-line-tabs-function #'ae-tab-buffers
      tab-line-tab-name-function (lambda (buffer &optional _buffers)
                                   (ae-display-name buffer))
      tab-line-new-tab-choice #'ae-new-document
      tab-line-close-tab-function
      (lambda (tab)
        (ae-close-buffer (if (bufferp tab) tab (cdr (assq 'buffer tab)))))
      tab-line-tab-face-functions nil
      tab-line-close-button-show t
      tab-line-new-button-show t
      tab-line-separator "")
(global-tab-line-mode 1)
(setq tab-line-close-button
      (propertize "  ×" 'keymap tab-line-tab-close-map
                  'mouse-face 'tab-line-close-highlight
                  'help-echo "Close tab")
      tab-line-new-button
      (propertize "   +   " 'keymap tab-line-add-map
                  'mouse-face 'tab-line-highlight
                  'help-echo "New document"))

;;; ---------------------------------------------------------------------
;;; Keys
;;; ---------------------------------------------------------------------
(dolist (binding
         '(("s-n" . ae-new-document)
           ("s-N" . make-frame-command)
           ("s-o" . ae-open-file)
           ("s-s" . ae-save)
           ("s-S" . ae-save-as)
           ("s-w" . ae-close-tab)
           ("s-W" . delete-frame)
           ("s-q" . save-buffers-kill-emacs)
           ("s-z" . undo-only)
           ("s-Z" . undo-redo)
           ("s-x" . kill-region)
           ("s-c" . kill-ring-save)
           ("s-v" . yank)
           ("s-a" . mark-whole-buffer)
           ("s-f" . isearch-forward)
           ("s-g" . isearch-repeat-forward)
           ("s-G" . isearch-repeat-backward)
           ("s-l" . goto-line)
           ("s-;" . ispell-buffer)
           ("s-t" . menu-set-font)
           ("s-," . customize)
           ("s-/" . comment-line)
           ("s-=" . text-scale-increase)
           ("s--" . text-scale-decrease)
           ("s-0" . text-scale-set)
           ("s-`" . other-frame)
           ("s-{" . tab-line-switch-to-prev-tab)
           ("s-}" . tab-line-switch-to-next-tab)
           ("s-<left>" . move-beginning-of-line)
           ("s-<right>" . move-end-of-line)
           ("s-<up>" . beginning-of-buffer)
           ("s-<down>" . end-of-buffer)))
  (global-set-key (kbd (car binding)) (cdr binding)))
(define-key isearch-mode-map (kbd "s-v") #'isearch-yank-kill)
(define-key isearch-mode-map (kbd "s-g") #'isearch-repeat-forward)
(define-key isearch-mode-map (kbd "s-G") #'isearch-repeat-backward)

;;; ---------------------------------------------------------------------
;;; Editing behavior
;;; ---------------------------------------------------------------------
(delete-selection-mode 1)                ; typing replaces the selection
(context-menu-mode 1)                    ; right-click menu
(global-auto-revert-mode 1)              ; reload files changed on disk
(save-place-mode 1)                      ; reopen files at the last position
(savehist-mode 1)
(recentf-mode 1)                         ; File > Open Recent
(column-number-mode 1)
(blink-cursor-mode -1)
(when (fboundp 'pixel-scroll-precision-mode)
  (pixel-scroll-precision-mode 1))       ; smooth trackpad scrolling
(setq-default cursor-type '(bar . 2)
              indent-tabs-mode nil
              line-spacing 0.15)
(setq use-short-answers t
      save-interprogram-paste-before-kill t
      recentf-max-saved-items 100
      ring-bell-function #'ignore)

;; Spelling: Spell-Check Buffer (Tools > Spell Checking, Cmd-;, and the
;; toolbar button) walks through the document with aspell.
(setq ispell-program-name (or (executable-find "aspell") "aspell")
      ispell-dictionary "en_US")

;; Right-clicking an underlined word offers its corrections, as in other
;; Mac apps, in place of the general right-click menu.
(with-eval-after-load 'flyspell
  (define-key flyspell-mouse-map [down-mouse-3] #'flyspell-correct-word)
  (define-key flyspell-mouse-map [mouse-3] #'ignore))

(defun ae-prose-setup ()
  "Set up a prose buffer: soft wrap, centered column, optional spelling."
  (visual-line-mode 1)
  (if (derived-mode-p 'tex-mode 'TeX-mode 'bibtex-mode)
      (display-line-numbers-mode 1)
    (setq-local visual-fill-column-width ae-prose-width)
    (visual-fill-column-mode 1))
  (when ae-spell-as-you-type
    (flyspell-mode 1)))

(add-hook 'text-mode-hook #'ae-prose-setup)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'conf-mode-hook #'display-line-numbers-mode)

;;; ---------------------------------------------------------------------
;;; Scratch buffer: plain text, shown at startup, kept between sessions.
;;; ---------------------------------------------------------------------
(setq initial-major-mode 'text-mode
      initial-scratch-message nil
      initial-buffer-choice (lambda () (get-buffer-create "*scratch*")))

(defvar ae-scratch-file (locate-user-emacs-file "scratch.txt")
  "File that holds the text of the scratch buffer between sessions.")
(defvar ae--scratch-restored nil
  "Non-nil once the saved scratch text is loaded; nothing is saved before.")

(defun ae-scratch-restore ()
  "Load the saved scratch text into the scratch buffer."
  (with-current-buffer (get-buffer-create "*scratch*")
    (when (file-exists-p ae-scratch-file)
      (erase-buffer)
      (insert-file-contents ae-scratch-file)
      (goto-char (point-min)))
    (set-buffer-modified-p nil)
    (setq ae--scratch-restored t)))

(defun ae-scratch-save ()
  "Write the scratch buffer to `ae-scratch-file'."
  (when-let* ((buffer (and ae--scratch-restored (get-buffer "*scratch*"))))
    (with-current-buffer buffer
      (write-region nil nil ae-scratch-file nil 'silent))))

(unless noninteractive
  (add-hook 'emacs-startup-hook #'ae-scratch-restore)
  (add-hook 'kill-emacs-hook #'ae-scratch-save)
  (run-with-idle-timer 30 t #'ae-scratch-save))

;;; ---------------------------------------------------------------------
;;; Status line: name, unsaved dot, kind of document, cursor position.
;;; ---------------------------------------------------------------------
(defface ae-accent '((t :inherit default))
  "Face carrying the accent color; set by `ae-apply-appearance'.")

(setq-default mode-line-format
              '(" "
                (:eval (if (and (buffer-modified-p)
                                (or buffer-file-name buffer-offer-save))
                           (propertize "● " 'face 'ae-accent)
                         ""))
                (:eval (propertize (ae-display-name)
                                   'face 'mode-line-buffer-id))
                "     "
                (:eval (format-mode-line mode-name))
                (:eval (if buffer-read-only "     Read-only" ""))
                mode-line-format-right-align
                "Line %l, Column %c  "))

;; No "For information about GNU Emacs..." line at startup.
(defun display-startup-echo-area-message () (message nil))

;;; ---------------------------------------------------------------------
;;; Appearance: follows the macOS Light/Dark setting as it changes.
;;; ---------------------------------------------------------------------
(defconst ae-palettes
  '((dark  (bg . "#1c1d21") (strip . "#16171a") (fg . "#dcdde3")
           (muted . "#9a9ca6") (faint . "#5f626c") (accent . "#4cc2d6")
           (warm . "#e0a458") (select . "#24464f") (icon . "#c9cbd3"))
    (light (bg . "#ffffff") (strip . "#eff1f3") (fg . "#1f2126")
           (muted . "#5d606a") (faint . "#9a9da6") (accent . "#0b7f96")
           (warm . "#8a4b0a") (select . "#cfeaf0") (icon . "#4a4c55")))
  "Colors for each macOS appearance.")

(defvar ae-appearance 'light "The appearance in use: `light' or `dark'.")

(defun ae-color (name &optional appearance)
  "Return the color NAME for APPEARANCE (default: the one in use)."
  (alist-get name (alist-get (or appearance ae-appearance) ae-palettes)))

(defconst ae-ui-font
  (if (eq system-type 'darwin) ".AppleSystemUIFont" "Sans Serif")
  "Font family for tabs and the status line: the macOS system font.")

(defun ae-default-font ()
  "Return the family for text: Fira Code if installed, else Menlo."
  (if (and (display-graphic-p) (find-font (font-spec :family "Fira Code")))
      "Fira Code"
    "Menlo"))

(defun ae--theme-overrides (appearance)
  "Return Modus palette overrides that apply the APPEARANCE colors."
  (let ((bg (ae-color 'bg appearance)) (strip (ae-color 'strip appearance))
        (fg (ae-color 'fg appearance)) (muted (ae-color 'muted appearance))
        (accent (ae-color 'accent appearance))
        (warm (ae-color 'warm appearance)))
    `((bg-main ,bg) (bg-dim ,strip) (fg-main ,fg) (fg-dim ,muted)
      (cursor ,accent)
      (bg-region ,(ae-color 'select appearance)) (fg-region unspecified)
      (fringe unspecified)
      (bg-mode-line-active ,strip) (fg-mode-line-active ,muted)
      (bg-mode-line-inactive ,strip) (fg-mode-line-inactive ,muted)
      (border-mode-line-active unspecified)
      (border-mode-line-inactive unspecified)
      (bg-tab-bar ,strip) (bg-tab-current ,bg) (bg-tab-other ,strip)
      (bg-line-number-active unspecified)
      (bg-line-number-inactive unspecified)
      (fg-line-number-active ,fg)
      (fg-line-number-inactive ,(ae-color 'faint appearance))
      (keyword ,accent) (builtin ,accent) (type ,accent)
      (string ,warm) (constant ,warm)
      (comment ,muted) (docstring ,muted) (preprocessor ,muted)
      (fnname ,fg) (variable ,fg))))

(setq modus-operandi-palette-overrides (ae--theme-overrides 'light)
      modus-vivendi-palette-overrides (ae--theme-overrides 'dark)
      modus-themes-italic-constructs t)

(defun ae-polish-faces ()
  "Style tabs, status line and a few text faces for the appearance in use.
Run after a theme loads, since a theme resets these faces."
  (let ((bg (ae-color 'bg)) (strip (ae-color 'strip)) (fg (ae-color 'fg))
        (muted (ae-color 'muted)) (accent (ae-color 'accent))
        (tab-pad '(:line-width (14 . 8) :style flat-button))
        (bar-pad '(:line-width (8 . 6) :style flat-button)))
    (set-face-attribute 'default nil :family (ae-default-font) :height 130)
    (set-face-attribute 'fixed-pitch nil :family (ae-default-font))
    (set-face-attribute 'variable-pitch nil :family ae-ui-font)
    (set-face-attribute 'ae-accent nil :foreground accent)
    (set-face-attribute 'cursor nil :background accent)
    (set-face-attribute 'fringe nil :background bg)
    (set-face-attribute 'minibuffer-prompt nil :foreground accent)
    ;; Tabs.
    (set-face-attribute 'tab-line nil
                        :family ae-ui-font :height 120 :weight 'normal
                        :background strip :foreground muted
                        :box nil :overline nil :underline nil)
    (dolist (face '(tab-line-tab tab-line-tab-inactive))
      (set-face-attribute face nil :inherit 'tab-line :box tab-pad
                          :background strip :foreground muted
                          :weight 'normal :overline nil))
    (set-face-attribute 'tab-line-tab-current nil
                        :inherit 'tab-line :box tab-pad
                        :background bg :foreground fg
                        :weight 'medium :overline accent)
    (set-face-attribute 'tab-line-tab-modified nil
                        :inherit nil :slant 'normal
                        :foreground 'unspecified)
    (set-face-attribute 'tab-line-highlight nil
                        :background bg :foreground fg :box tab-pad)
    (set-face-attribute 'tab-line-close-highlight nil :foreground accent)
    ;; Status line.
    (dolist (face '(mode-line mode-line-inactive))
      (set-face-attribute face nil
                          :family ae-ui-font :height 115 :box bar-pad
                          :background strip :foreground muted
                          :overline nil :underline nil))
    (set-face-attribute 'mode-line-buffer-id nil
                        :foreground fg :weight 'medium)
    ;; LaTeX: commands in the accent, math in the warm color, headings
    ;; at text size.
    (when (featurep 'font-latex)
      (set-face-attribute 'font-latex-sedate-face nil :foreground accent)
      (set-face-attribute 'font-latex-math-face nil
                          :foreground (ae-color 'warm))
      (dolist (face '(font-latex-sectioning-0-face
                      font-latex-sectioning-1-face
                      font-latex-sectioning-2-face
                      font-latex-sectioning-3-face
                      font-latex-sectioning-4-face
                      font-latex-sectioning-5-face))
        (set-face-attribute face nil :height 1.0 :family 'unspecified
                            :inherit 'default :weight 'bold)))))

(with-eval-after-load 'font-latex (ae-polish-faces))

;;; ---------------------------------------------------------------------
;;; Toolbar: a short row of line icons drawn here as SVG.
;;; ---------------------------------------------------------------------
(defconst ae-icon-shapes
  '((new    . "<path d='M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z'/><path d='M14 3v5h5M12 12v6M9 15h6'/>")
    (open   . "<path d='M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z'/>")
    (save   . "<path d='M5 3h11l5 5v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z'/><path d='M7 3v5h8V3M7 21v-7h10v7'/>")
    (undo   . "<path d='M9 14L4 9l5-5'/><path d='M4 9h10a6 6 0 0 1 0 12h-3'/>")
    (redo   . "<path d='M15 14l5-5-5-5'/><path d='M20 9H10a6 6 0 0 0 0 12h3'/>")
    (cut    . "<circle cx='6' cy='6' r='3'/><circle cx='6' cy='18' r='3'/><path d='M8.1 8.1L20 20M8.1 15.9L20 4'/>")
    (copy   . "<rect x='9' y='9' width='12' height='12' rx='2'/><path d='M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1'/>")
    (paste  . "<rect x='8' y='2' width='8' height='4' rx='1'/><path d='M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2'/>")
    (search . "<circle cx='11' cy='11' r='7'/><path d='M21 21l-4.3-4.3'/>")
    (spell  . "<path d='M3 16l4-10 4 10M4.5 12.5h5M13 17l3 3 5-6'/>")
    (build  . "<path d='M7 4.5v15a1 1 0 0 0 1.5.9l12-7.5a1 1 0 0 0 0-1.8l-12-7.5A1 1 0 0 0 7 4.5z'/>")
    (view   . "<path d='M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z'/><circle cx='12' cy='12' r='3'/>"))
  "SVG shapes for the toolbar icons, on a 24 by 24 grid.")

(defun ae-icon-svg (name)
  "Return the SVG source of the toolbar icon NAME in the current colors."
  (format "<svg xmlns='http://www.w3.org/2000/svg' width='22' height='22' viewBox='0 0 24 24' fill='none' stroke='%s' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'>%s</svg>"
          (ae-color 'icon) (alist-get name ae-icon-shapes)))

(defun ae-icon-image (name)
  "Return the toolbar image for the icon NAME, with a clear background.
Emacs draws an SVG on a solid rectangle in the window color; the
heuristic mask turns that rectangle transparent so only the strokes
show on the toolbar."
  (create-image (ae-icon-svg name) 'svg t
                :ascent 'center
                :background (ae-color 'bg)
                :mask 'heuristic))

(defconst ae-tool-bar-items
  '((new "New" ae-new-document)
    (open "Open" ae-open-file)
    (save "Save" ae-save)
    (sep-1)
    (undo "Undo" undo-only)
    (redo "Redo" undo-redo)
    (sep-2)
    (cut "Cut" kill-region)
    (copy "Copy" kill-ring-save)
    (paste "Paste" yank)
    (sep-3)
    (search "Find" isearch-forward)
    (spell "Spell-Check Buffer" ispell-buffer)
    (sep-4 nil nil ae-latex-buffer-p)
    (build "Build PDF" ae-latex-build ae-latex-buffer-p)
    (view "View PDF" ae-latex-view ae-latex-buffer-p))
  "Toolbar buttons as (ICON LABEL COMMAND [SHOW-P]).
An entry without a COMMAND is a separator.  A button with SHOW-P is
shown only in buffers where that function returns non-nil.")

(defun ae-latex-buffer-p ()
  "Return non-nil when the current buffer is a LaTeX document."
  (derived-mode-p 'LaTeX-mode 'latex-mode))

(defun ae-latex-build ()
  "Save the LaTeX document and build its PDF with latexmk."
  (interactive)
  (let ((TeX-save-query nil))
    (TeX-save-document #'TeX-master-file))
  (TeX-command "LaTeXMk" #'TeX-master-file -1))

(defun ae-latex-view ()
  "Open the PDF built from the LaTeX document."
  (interactive)
  (TeX-view))

(defun ae-build-tool-bar ()
  "Replace the default toolbar with the awesome-emacs one."
  (let ((map (make-sparse-keymap)))
    (dolist (item ae-tool-bar-items)
      (let ((show (and (nth 3 item) `(:visible (,(nth 3 item))))))
        (define-key-after map (vector (car item))
          (if (nth 2 item)
              `(menu-item ,(nth 1 item) ,(nth 2 item)
                          :image ,(ae-icon-image (car item))
                          :help ,(nth 1 item) ,@show)
            `(menu-item "--" nil ,@show)))))
    (setq tool-bar-map map)))

(tool-bar-mode 1)

(defun ae-system-appearance ()
  "Return `dark' or `light' for the current macOS setting."
  (cond ((bound-and-true-p ns-system-appearance))
        ((and (eq system-type 'darwin)
              (string-match-p
               "Dark" (shell-command-to-string
                       "defaults read -g AppleInterfaceStyle 2>/dev/null")))
         'dark)
        (t 'light)))

(defun ae-apply-appearance (appearance)
  "Switch theme, title bar and toolbar icons to APPEARANCE."
  (setq ae-appearance (if (eq appearance 'dark) 'dark 'light))
  (mapc #'disable-theme custom-enabled-themes)
  (load-theme (if (eq ae-appearance 'dark) 'modus-vivendi 'modus-operandi) t)
  (setf (alist-get 'ns-appearance default-frame-alist) ae-appearance)
  (setf (alist-get 'background-color default-frame-alist) (ae-color 'bg))
  (setf (alist-get 'foreground-color default-frame-alist) (ae-color 'fg))
  (dolist (frame (frame-list))
    (when (display-graphic-p frame)
      (set-frame-parameter frame 'ns-appearance ae-appearance)))
  (ae-polish-faces)
  (ae-build-tool-bar)
  (force-mode-line-update t))

(ae-apply-appearance (ae-system-appearance))
(add-hook 'ns-system-appearance-change-functions #'ae-apply-appearance)

;; The fonts, tabs and toolbar above change how much room a window needs,
;; so set the first window to its intended size once they are in place.
(defun ae-size-first-frame ()
  "Give the first window the size asked for in `default-frame-alist'."
  (when (display-graphic-p)
    (set-frame-size nil
                    (alist-get 'width default-frame-alist 88)
                    (alist-get 'height default-frame-alist 36))))
(add-hook 'window-setup-hook #'ae-size-first-frame)

;; Opening several files at once (from the command line) shows the last
;; one in a single window, each file in its own tab, with no buffer list.
(setq inhibit-startup-buffer-menu t)
(add-hook 'window-setup-hook #'delete-other-windows)

;; One toolbar everywhere: some modes add buttons of their own, drawn in
;; a different style (preview-latex, Info).  Drop those so every icon in
;; the toolbar comes from `ae-icon-shapes'.
(defun ae-keep-one-tool-bar ()
  "Remove toolbar buttons that the current major mode added."
  (when (local-variable-p 'tool-bar-map)
    (kill-local-variable 'tool-bar-map))
  (let ((map (current-local-map)))
    (when (and map (lookup-key map [tool-bar]))
      (define-key map [tool-bar] nil t))))
(add-hook 'after-change-major-mode-hook #'ae-keep-one-tool-bar 90)

;; LaTeX: Command-B builds, and sub- and superscripts stay on the text
;; line so lines keep an even height.
(setq font-latex-fontify-script nil)
(with-eval-after-load 'latex
  (define-key LaTeX-mode-map (kbd "s-b") #'ae-latex-build))
(add-hook 'server-after-make-frame-hook
          (lambda () (ae-apply-appearance (ae-system-appearance))))

;;; ---------------------------------------------------------------------
;;; Emacs Client.app needs a running server.
;;; ---------------------------------------------------------------------
(unless noninteractive
  (require 'server)
  (unless (server-running-p) (server-start)))

;;; ---------------------------------------------------------------------
;;; Your own settings: user.el is loaded last and never overwritten.
;;; ---------------------------------------------------------------------
(load (locate-user-emacs-file "user.el") 'noerror 'nomessage)

;;; init.el ends here
