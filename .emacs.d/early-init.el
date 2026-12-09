;;; early-init.el --- Suppress system site-lisp warnings -*- lexical-binding: t; -*-

;; Silence "Missing lexical-binding cookie" warnings from distro site-lisp files
(setq warning-suppress-types '((files)))

;; Optional: also suppress native-comp async warnings from legacy packages
(setq native-comp-async-report-warnings-errors 'silent)
(setq site-run-file nil)
