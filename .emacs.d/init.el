;;; -*- lexical-binding: t; -*-

;; -- melpa init start
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
;; -- melpa init end

(setq trusted-content :all)
(setq-default untrusted-content nil)

;; Install package

;; This is vim bindings
(use-package evil
  :ensure t
  :init
  (setq evil-want-integration t
        evil-want-keybinding nil
	evil-undo-system 'undo-redo
  )
  :config
  (evil-mode 1)
)

;; this is helper with evil for more emacs actiosn
(use-package evil-collection
  :after evil
  :ensure t
  :config
  (evil-collection-init)
)

;; this provides mappings and shows the keys
(use-package which-key
  :init
  (setq which-key-idle-delay 0.3)
  :config
  (which-key-mode 1))

;; themes
(use-package doom-themes
  :ensure t
  :config
  (load-theme 'doom-dark+ t)
)

;; this is the menu that comes up
(use-package vertico
  :ensure t
  :init
  (vertico-mode 1)
  :custom
  (vertico-cycle t)
  :bind
  (:map vertico-map
    ("C-j" . vertico-next)
    ("C-k" . vertico-previous)
    ("C-l" . vertico-insert)
    ("M-h" . vertico-directory-up)
    ("C-v" . (lambda ()
              "Open selection in current window and keep previous buffer in a right split."
              (interactive)
              (let ((origin-win (minibuffer-selected-window)))
				;; below things a dirty hack to ensure that this runs after all eval so consult is done
				;; since emacs eval loop is single threaded this works and since nothing is blocking afterwards
				;; this will lead to a defferred eval. This could fail if anything else in between the exec will also
				;; do a deffered exec.
                (run-at-time
                  0 nil
                  (lambda ()
                    (when (window-live-p origin-win)
                      (when-let ((prev-buf (caar (window-prev-buffers origin-win))))
                        (let ((new-win (split-window-right nil origin-win)))
                          (set-window-buffer new-win prev-buf)
						)
					  )
				    )
				  )
				)
			  )
             (vertico-exit)
		   )
	)
    ("C-s" . (lambda ()
              "Open selection in current window and keep previous buffer in a right split."
              (interactive)
              (let ((origin-win (minibuffer-selected-window)))
				;; below things a dirty hack to ensure that this runs after all eval so consult is done
				;; since emacs eval loop is single threaded this works and since nothing is blocking afterwards
				;; this will lead to a defferred eval. This could fail if anything else in between the exec will also
				;; do a deffered exec.
                (run-at-time
                  0 nil
                  (lambda ()
                    (when (window-live-p origin-win)
                      (when-let ((prev-buf (caar (window-prev-buffers origin-win))))
                        (let ((new-win (split-window-below nil origin-win)))
                          (set-window-buffer new-win prev-buf)
						)
					  )
				    )
				  )
				)
			  )
             (vertico-exit)
		   )
	)
  )
)

;; this is vertico for directories and their searching
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind
  (:map vertico-map
     ("RET" . vertico-directory-enter)
     ("DEL" . vertico-directory-delete-char)
     ("M-DEL" . vertico-directory-delete-word)
  )
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy)
)

;; this is for fuzzy search with vertico and other things
;; provides suggestions
(use-package orderless
  :ensure t
  :custom
  (completion-styles '(orderless basic))
  (completion-category-overrides '((file (styles basic partial-completion))))
)

;; adds annotations and helpers for the completions with vertico
(use-package marginalia
  :ensure t
  :init
  (marginalia-mode 1)
)

;; this manages buffers search etc.
(use-package consult
  :ensure t
  :bind
  (
   ("C-x b" . consult-buffer)
   ("M-y" . consult-yank-pop)
   ("M-g g" . consult-goto-line)
   ("M-g i" . consult-imenu)
   ("M-s r" . consult-ripgrep)
   ("M-s l" . consult-line)
   ("M-s f" . consult-find)
   :map minibuffer-local-map
   ("C-r" . consult-history)
  )
  :custom
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
)

;;; Dired (Built-in File Manager + wdired)
(use-package dired
  :ensure nil
  :commands (dired dired-jump)
  :custom
  ;; Group directories first (GNU ls), human-readable sizes, reuse single Dired buffer
  (dired-listing-switches "-agho --group-directories-first")
  (dired-kill-when-opening-new-dired-buffer t)
  (dired-dwim-target t) ; Smart copy/rename target when two Dired windows are open
)

;; collapse files
(use-package wdired
  :ensure nil
  :after dired
  :custom
  ;; Allow editing file permissions directly alongside filenames in wdired (C-x C-q)
  (wdired-allow-to-change-permissions t)
)

;; Spacebar leader key with override priority
(use-package general
  :ensure t
  :after evil
  :config
  (general-create-definer my/leader-keys
    :states '(normal visual motion)
    :keymaps 'override
    :prefix "SPC"
    :global-prefix "C-SPC"
  )

  (my/leader-keys
    "SPC" '(execute-extended-command :which-key "M-x")
    ";"   '(consult-buffer :which-key "Switch Buffer")
    "s"   '(consult-ripgrep :which-key "Search Project")

    ;; Buffers
    "b"   '(:ignore t :which-key "buffers")
    "bd"  '(kill-current-buffer :which-key "Kill buffer")
    "bn"  '(next-buffer :which-key "Next buffer")
    "bp"  '(previous-buffer :which-key "Previous buffer")

    ;; Files
    "f"   '(:ignore t :which-key "files")
    "ff"  '(project-find-file :which-key "Find file in project")
    "fd"  '(dired-jump :which-key "Dired current dir")

    ;; Windows
    "w"   '(:ignore t :which-key "windows")
    "wv"  '(split-window-right :which-key "Split vertical")
    "ws"  '(split-window-below :which-key "Split horizontal")
    "wd"  '(delete-window :which-key "Close window")
    "wh"  '(evil-window-left :which-key "Move left")
    "wj"  '(evil-window-down :which-key "Move down")
    "wk"  '(evil-window-up :which-key "Move up")
    "wl"  '(evil-window-right :which-key "Move right")
	"wV" '(
		   (lambda ()
			 (interactive)
			 (let (
				   (prev (or (caar (window-prev-buffers))
							 (other-buffer (current-buffer) t)
						 )
				   )
				   (new-win (split-window-right))
				  )
				(set-window-buffer new-win prev)
			 )
		   )
		   :which-key "split current window and vertically and show other buffer"
		  )
	"wS" '(
		   (lambda ()
			 (interactive)
			 (let (
				   (prev (or (caar (window-prev-buffers))
							 (other-buffer (current-buffer) t)
						 )
				   )
				   (new-win (split-window-below))
				  )
				(set-window-buffer new-win prev)
			 )
		   )
		   :which-key "split current window and vertically and show other buffer"
		  )
   )
)

(use-package dired-collapse
  :ensure t
  :hook (dired-mode . dired-collapse-mode))

(use-package magit
  :ensure t
  :defer t
)

;; -- end packages setup

;; -- start view configuration
(setq-default ident-tabs-mode nil)
(setq-default tab-width 4)
(tool-bar-mode -1)
(menu-bar-mode -1)
(scroll-bar-mode -1)
(setq x-meta-keysym 'super)
(setq x-super-keysym 'meta)
(setq display-line-numbers-type 'relative)
(global-display-line-numbers-mode 1)
(column-number-mode 1)
(dolist (mode '(org-mode-hook
		term-mode-hook
		vterm-mode-hook
		eshell-mode-hook
		dired-mode-hook))
  (add-hook mode (lambda () (display-line-numbers-mode 0)))
)
(setq inhibit-startup-screen t)
;; -- end view configuration

;; -- start lsp setup modules
;; (require ')
;; -- end lsp setup modules

;; Some convinience
(with-eval-after-load 'evil
  (evil-define-key 'normal dired-mode-map
    (kbd "a") #'dired-create-empty-file
    (kbd "C-v") (lambda ()
		 (interactive)
		 (let ((file (dired-get-file-for-visit)))
		   (select-window (split-window-right))
		   (find-file file)
		 )
               )
    (kbd "C-s") (lambda ()
		 (interactive)
		 (let ((file (dired-get-file-for-visit)))
		   (select-window (split-window-below))
		   (find-file file)
		 )
               )
  )
)

;; import modules in ~/.emacs.d/lisp
(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))
(require 'lsp-setup)

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-selected-packages
   '(consult dired-collapse doom-themes embark embark-consult
			 evil-collection general magit maigt marginalia orderless
			 vertico))
 '(safe-local-variable-values
   '((eval c-set-offset 'inlambda 0) (eval c-set-offset 'access-label '-)
	 (eval c-set-offset 'substatement-open 0)
	 (eval c-set-offset 'arglist-cont-nonempty '+)
	 (eval c-set-offset 'arglist-cont 0)
	 (eval c-set-offset 'arglist-intro '+)
	 (eval c-set-offset 'inline-open 0)
	 (eval c-set-offset 'defun-open 0)
	 (eval c-set-offset 'innamespace 0) (indicate-empty-lines . t)
	 (c-block-comment-prefix . "  "))))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )
