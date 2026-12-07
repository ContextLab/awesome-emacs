;;; early-init.el --- awesome-emacs: window setup before the first frame -*- lexical-binding: t -*-

;; Part of awesome-emacs (https://github.com/ContextLab/awesome-emacs).
;; This file is replaced on every install; put your own settings in user.el.

;; New windows: 88 columns by 36 lines (wide enough for the whole toolbar
;; beside the title), never maximized, icon toolbar, native scroll bar,
;; title bar blended into the editor, padded edges.
(setq default-frame-alist
      '((width . 88)
        (height . 36)
        (tool-bar-lines . 1)
        (vertical-scroll-bars . right)
        (ns-transparent-titlebar . t)
        (left-fringe . 16)
        (right-fringe . 16)))

;; Paint the first frame in the right color for the macOS appearance, so a
;; dark desktop does not get a white flash before the theme loads.
(when (and (eq system-type 'darwin)
           (string-match-p
            "Dark"
            (with-output-to-string
              (with-current-buffer standard-output
                (ignore-errors
                  (call-process "defaults" nil t nil
                                "read" "-g" "AppleInterfaceStyle"))))))
  (push '(background-color . "#1c1d21") default-frame-alist)
  (push '(foreground-color . "#dcdde3") default-frame-alist)
  (push '(ns-appearance . dark) default-frame-alist))

(setq frame-resize-pixelwise t
      inhibit-startup-screen t)

;;; early-init.el ends here
