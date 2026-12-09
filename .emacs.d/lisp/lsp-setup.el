;;; -*- lexical-binding: t; -*-


(setq eglot-extend-to-xref t)

(defvar my/jdtls-bundle-dirs
  '("~/dap/java-debug/extension/server/"
    "~/dap/vscode-java-test/extension/server/")
  "List of directories containing `jdtls' OSGi bundle JARs (java-debug, vscode-java-test, etc.).")

(defun my/jdtls-collect-bundles (&optional dirs)
  "Return a list of OSGi `.jar' bundle paths across DIRS (defaults to `my/jdtls-bundle-dirs')."
  (let* ((target-dirs (or dirs my/jdtls-bundle-dirs))
         (jars (mapcan (lambda (dir)
                         (let ((expanded-dir (expand-file-name dir)))
                           (when (file-directory-p expanded-dir)
                             (file-expand-wildcards (expand-file-name "*.jar" expanded-dir)))))
                       target-dirs)))
    (cl-remove-if
     (lambda (jar)
       (string-match-p "runner-jar-with-dependencies\\.jar$\\|jacocoagent\\.jar$" jar))
     jars)))

(defun my/jdtls-command (&optional _interactive)
  (let* (
		 (root (or (when-let ((proj (project-current)))
					(project-root proj)
					)
				 default-directory
				 )
		  )
		 (project-name (file-name-nondirectory (directory-file-name root)))
		 (project-hash (md5 (expand-file-name root)))
		 (workspace-dir (expand-file-name
						 (format "/home/gautam/.workspace%s-%s" project-name project-hash)
						)
		 )
		)
	(list "/home/gautam/lsp/jdt-language-server/bin/jdtls"
	   "-data" workspace-dir
	   "--jvm-arg=-Xmx4G"
	   "--jvm-arg=-XX:+UseZGC"
	)
  )
)

(defun my/metals-commnd (&optional _interactive)
  '("/home/gautam/.cache/metals/metals"
	"-J-Xmx4G"
	"-J-XX:+UseZGC"
	"-Dmetals.client=emacs"
   )
)

(defun my/metals-project-running (project)
  (when project
	(seq-some
	 (lambda (server)
	   (string-match-p "metals"
					   (string-join
						(process-command (jsonrpc--process server)) " ")
					   ))
		(gethash project eglot--servers-by-project)
	 )
	)
)

(defun my/jdtls-server (&optional _interactive)
  (let* (
		 (proj (project-current))
		 (root (if proj (project-root proj) default-directory))
		 (has-scala-build (or (file-exists-p (expand-file-name "build.sbt" root))
							  (file-exists-p (expand-file-name "build.sc" root))
							  (file-exists-p (expand-file-name ".metals" root))
						  )
		 )
	    )
    (if (or
    	   (my/metals-project-running proj)
    	   has-scala-build
    	  )
    	(my/metals-command)
     (let ((bundle-jars (my/jdtls-collect-bundles)))
       (append (my/jdtls-command)
               (list :initializationOptions
                     (append '(:extendedClientCapabilities (:classFileContentsSupport t))
                             (when bundle-jars
                               `(:bundles ,(vconcat bundle-jars))))))
     )
    )
  )
)

;; Remap classic c/c++ modes to native tree-sitter modes
(setq major-mode-remap-alist
  '(
    (c-mode . c-ts-mode)
    (c++-mode . c++-ts-mode)
    (c-or-c++-mode . c-or-c++-ts-mode)
    (java-mode . java-ts-mode)
   )
)

(use-package scala-mode
  :ensure t
  :interpreter ("scala" . scala-mode)
  :mode
  (
   ("\\.scala\\'" . scala-mode)
   ("\\.sbt\\'" . scala-mode)
   ("\\.sc\\'" . scala-mode)
  )
)

(use-package sbt-mode
  :ensure t
  :commands (sbt-start sbt-command)
  :config
  (substitute-key-definition
   'minibuffer-complete-word
   'self-insert-command
   minibuffer-local-completion-map
  )
  (setq sbt:program:options '("-Dsbt.supershell=false"))
)

;; Treesitter grammar and indentation helper
(use-package treesit
  :ensure nil
  :custom
  (treesit-font-lock-level 4)
  (c-ts-mode-indent-style 'bsd)
  (c-ts-mode-ident-offset 4)
  :config
  (setq treesit-language-source-alist
    '(
      (c "https://github.com/tree-sitter/tree-sitter-c")
      (cpp "https://github.com/tree-sitter/tree-sitter-cpp")
      (java "https://github.com/tree-sitter/tree-sitter-java")
      (scala "https://github.com/tree-sitter/tree-sitter-scala")
     )
  )
)

;; Eglot LSP client configuration
(use-package eglot
  :ensure nil
  :hook
  (
   (c-ts-mode . eglot-ensure)
   (c++-ts-mode . eglot-ensure)
   (c-mode . eglot-ensure)
   (c++-mode . eglot-ensure)
   (scala-mode . eglot-ensure)
   (scala-ts-mode . eglot-ensure)
   (java-ts-mode . eglot-ensure)
   (java-mode . eglot-ensure)
  )
  :custom
  (eglot-autoshutdown t)
  (eglot-events-buffer-size 0)
  (eglot-sync-connect nil)
  :config
  (add-to-list
   'eglot-server-programs
   '(
     (c-ts-mode c++-ts-mode c-mode c++-mode)
     . ("clangd"
	"-j=4"
	"--background-index"
	"--clang-tidy"
	"--completion-style=detailed"
	"--header-insertion=iwyu"
	"--pch-storage=disk"
	"--malloc-trim"
       )
    )
  )
  (add-to-list
   'eglot-server-programs
   '(
     (scala-mode scala-ts-mode)
     . (lambda (&optional _interactive) (my/metals-commnd))
    )
  )
  (add-to-list
   'eglot-server-programs
   '(
     (java-mode java-ts-mode)
     . my/jdtls-server
    )
  )
  (setq-default eglot-workspace-configuration
		'(:metals (:superMethodLensesEnabled t
			   :showImplicitArguments nil
			   :showInferredType nil
			   )
				  :java (:maven (:downloadSources t)
						 :eclipse (:downloadSources t)
						 :references (:includeDecompiledSources t)
						 :contentProvider (:preferred "fernflower"))
	     )
  )
)

;; Completion popup with Corfu, try this if ever gives problems
;; just move to company mode
(use-package corfu
  :ensure t
  :init
  (global-corfu-mode 1)
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.15)
  (corfu-auto-prefix 2)
  (corfu-cycle t)
  :bind
  (:map corfu-map
    ("C-j" . corfu-next)
    ("C-k" . corfu-previous)
    ("TAB" . corfu-insert)
    ("<tab>" . corfu-insert)
  )
)

;; Flymake inline diagnostics
(use-package flymake
  :ensure nil
  :custom
  (flymake-no-changes-timeout 0.3)
)

;; dape setup for DAP and debugging
(use-package dape
  :ensure t
  :custom
  (dape-buffer-window-arrangement 'right)
  (dape-inlay-hints t)
  :config
  (add-hook 'kill-emacs-hook #'dape-breakpoint-save)
  (add-hook 'after-init-hook #'dape-breakpoint-load)
)

(use-package markdown-mode
  :ensure t
  :custom
  (markdown-fontify-code-blocks-natively t)
)

(use-package eldoc
  :ensure nil
  :custom
  (eldoc-echo-area-use-multiline-p nil)
  (eldoc-documentation-strategy #'eldoc-documentation-compose-eagerly)
  (eldoc-display-functions '(eldoc-display-in-buffer))
  :config
  (defun my/close-eldoc-window (&rest _)
    "Close the `*eldoc*' split window if visible, keeping the buffer alive."
    (when-let ((win (get-buffer-window "*eldoc*" t)))
      (quit-window nil win)))

  ;; Clean up old advice if reloading in-place, then attach window-close advice
  (with-eval-after-load 'evil
    (advice-remove 'evil-force-normal-state #'my/kill-eldoc-buffer)
    (advice-add 'evil-force-normal-state :before #'my/close-eldoc-window))

  ;; Format `*eldoc*' whenever it is displayed
  (add-hook 'window-buffer-change-functions
            (lambda (&rest _)
              (when-let ((buf (get-buffer "*eldoc*")))
                (with-current-buffer buf
                  (unless (bound-and-true-p my/eldoc-formatted-p)
                    (setq-local my/eldoc-formatted-p t)
                    (setq-local line-spacing 0.15)
                    (setq-local left-margin-width 1)
                    (setq-local right-margin-width 1)
                    (visual-line-mode 1))))))
)

(defun my/metals-exec (command)
  (if-let ((server (eglot-current-server)))
    (eglot-execute-command server command nil)
    (user-error "No active metals server in this buffer")
  )  
)

(defun my/metals-build-import ()
  (interactive)
  (my/metals-exec "metals.build-import")
)

(defun my/metals-build-connect ()
  (interactive)
  (my/metals-exec "metals.build-connect")
)

(defun my/metals-doctor-run ()
  (interactive)
  (my/metals-exec "metals.doctor-run")
)

(defun my/metals-compile-cascade ()
  (interactive)
  (my/metals-v2-exec "metals.compile-cascade")
)

(defun my/java--collect-test-nodes (server item)
  "Recursively flatten ITEM and all nested children (`@Nested' classes and methods)."
  (let* ((inline-children (append (plist-get item :children) nil))
         (children (or inline-children
                       (when (member (plist-get item :testLevel) '(4 5))
                         (append (eglot-execute-command
                                  server
                                  "vscode.java.test.findDirectTestChildrenForClass"
                                  (vector (json-encode item)))
                                 nil)))))
    (cons item
          (mapcan (lambda (child)
                    (my/java--collect-test-nodes server child))
                  children))))

(defun my/java--resolve-test-item (server uri target-line &optional method-p)
  "Resolve the most specific JUnit/TestNG item at TARGET-LINE (1-based) in URI.
When METHOD-P is non-nil, returns the matching `@Test' method (`testLevel' 6).
When METHOD-P is nil, returns the innermost enclosing class (`testLevel' 5),
supporting both top-level test classes and JUnit 5 `@Nested' inner classes."
  (let* ((roots (append (eglot-execute-command
                         server
                         "vscode.java.test.findTestTypesAndMethods"
                         (vector uri))
                        nil))
         (all-nodes (mapcan (lambda (root)
                              (my/java--collect-test-nodes server root))
                            roots))
         ;; `vscode-java-test' 0.43.x uses testLevel 5 for Class and 6 for Method
         (desired-level (if method-p 6 5))
         (best-item nil)
         (best-span most-positive-fixnum))
    (dolist (item all-nodes)
      (let* ((level (plist-get item :testLevel))
             (range (plist-get item :range))
             (start-line (1+ (plist-get (plist-get range :start) :line)))
             (end-line (1+ (plist-get (plist-get range :end) :line)))
             (span (- end-line start-line)))
        (when (and (eql level desired-level)
                   (<= start-line target-line)
                   (>= end-line target-line)
                   (< span best-span))
          (setq best-item item
                best-span span))))
    ;; Fallback when cursor is above the class declaration (e.g., imports/package lines)
    (or best-item
        (unless method-p
          (cl-find-if (lambda (item) (eql (plist-get item :testLevel) 5)) all-nodes)))))

(defun my/java--summarize-junit-buffer (buf)
  "Parse Eclipse `RemoteTestRunner' protocol lines in BUF and message a summary."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (let ((total 0)
            (ended 0)
            (failed nil)
            (errored nil)
            (runtime-ms nil))
        (save-excursion
          (goto-char (point-min))
          (while (not (eobp))
            (let ((line (string-trim-right
                         (buffer-substring-no-properties
                          (line-beginning-position) (line-end-position))
                         "\r")))
              (cond
               ((string-match "^%TESTC  \\([0-9]+\\)" line)
                (setq total (string-to-number (match-string 1 line))))
               ((string-match "^%TESTE  [^,]+,\\(.*\\)$" line)
                (setq ended (1+ ended)))
               ((string-match "^%FAILED [^,]+,\\(.*\\)$" line)
                (push (match-string 1 line) failed))
               ((string-match "^%ERROR  [^,]+,\\(.*\\)$" line)
                (push (match-string 1 line) errored))
               ((string-match "^%RUNTIME\\([0-9]+\\)" line)
                (setq runtime-ms (string-to-number (match-string 1 line))))))
            (forward-line 1)))
        (let* ((failed (nreverse failed))
               (errored (nreverse errored))
               (fail-count (length failed))
               (err-count (length errored))
               (passed (max 0 (- ended fail-count err-count)))
               (run-count (max total ended))
               (time-str (if runtime-ms (format " in %.2fs" (/ runtime-ms 1000.0)) ""))
               (bad-names (append failed errored)))
          (if (and (= fail-count 0) (= err-count 0))
              (message "%s %d/%d passed%s"
                       (propertize "JUnit PASS:" 'face 'success)
                       passed run-count time-str)
            (message "%s %d passed, %d failed, %d errors%s [%s]"
                     (propertize "JUnit FAIL:" 'face 'error)
                     passed fail-count err-count time-str
                     (string-join bad-names ", "))))))))

(defun my/java--start-junit-result-listener (port)
  "Listen on 127.0.0.1:PORT for `RemoteTestRunner' output and summarize on exit."
  (let* ((proc-name (format "junit-result-listener-%s" port))
         (buf (get-buffer-create "*junit-results*")))
    (when (get-process proc-name)
      (delete-process proc-name))
    (with-current-buffer buf
      (erase-buffer))
    (make-network-process
     :name proc-name
     :host "127.0.0.1"
     :service port
     :server t
     :noquery t
     :coding 'utf-8-unix
     :filter (lambda (_proc chunk)
               (when (buffer-live-p buf)
                 (with-current-buffer buf
                   (goto-char (point-max))
                   (insert chunk))))
     :sentinel (lambda (proc event)
                 (when (string-match-p "\\(closed\\|broken\\|deleted\\|finished\\)" event)
                   ;; Accepted client sockets have `:remote' non-nil; the parent listener has `:server' t
                   (when (process-contact proc :remote)
                     (my/java--summarize-junit-buffer buf)
                     (when (get-process proc-name)
                       (delete-process proc-name)))
                   (when (process-live-p proc)
                     (delete-process proc)))))))

(defun my/java--prepare-junit-prog-args (prog-args-list &optional qualified-method)
  "Start the JUnit result socket on `-port' and filter to QUALIFIED-METHOD via `-test'."
  (let ((rest prog-args-list)
        (cleaned nil))
    (while rest
      (cond
       ((and (equal (car rest) "-port") (cadr rest))
        (my/java--start-junit-result-listener (string-to-number (cadr rest)))
        (setq cleaned (append cleaned (list "-port" (cadr rest)))
              rest (cddr rest)))
       ((and qualified-method (equal (car rest) "-testNameFile") (cadr rest))
        ;; Drop `-testNameFile <file>' when targeting a single method; `-test' replaces it
        (setq rest (cddr rest)))
       (t
        (setq cleaned (append cleaned (list (car rest)))
              rest (cdr rest)))))
    (if qualified-method
        (append cleaned (list "-test" qualified-method))
      cleaned)))

(defun my/java--launch-test-dape (server test-item)
  "Resolve JUnit launch arguments for TEST-ITEM via SERVER and launch under `dape'."
  (let* ((raw-full-name (plist-get test-item :fullName))
         (is-method (eql (plist-get test-item :testLevel) 6))
         (test-kind (plist-get test-item :testKind))
         ;; Split `pkg.Class#method(...)' into class name (`pkg.Class') and method name (`method')
         (parts (when raw-full-name (split-string raw-full-name "#")))
         (class-name (car parts))
         (method-name (when (cadr parts)
                        (replace-regexp-in-string "(.*)$" "" (cadr parts))))
         ;; JUnit 4 (testKind = 1) uses `Class,method'; JUnit 5/6 (testKind = 0) uses `Class:method'
         (sep (if (eql test-kind 1) "," ":"))
         (qualified-method (when (and is-method class-name method-name)
                             (format "%s%s%s" class-name sep method-name)))
         (arg-payload `(:uri ,(plist-get test-item :uri)
                        :projectName ,(plist-get test-item :projectName)
                        :testLevel 5
                        :testKind ,test-kind
                        :testNames ,(if class-name (vector class-name) [])))
         (raw-args (eglot-execute-command
                    server
                    "vscode.java.test.junit.argument"
                    (vector (json-encode arg-payload))))
         (test-args (if (plist-get raw-args :mainClass)
                        raw-args
                      (plist-get raw-args :body)))
         (main-class (plist-get test-args :mainClass))
         (project-name (plist-get test-args :projectName))
         (cwd (or (plist-get test-args :workingDirectory)
                  (when-let ((proj (project-current)))
                    (expand-file-name (project-root proj)))
                  default-directory))
         (class-paths (or (plist-get test-args :classpath) []))
         (module-paths (or (plist-get test-args :modulepath) []))
         (raw-prog-args (append (plist-get test-args :programArguments) nil))
         (final-prog-args (my/java--prepare-junit-prog-args raw-prog-args qualified-method))
         (prog-args (mapconcat #'identity final-prog-args " "))
         (vm-args-vec (plist-get test-args :vmArguments))
         (vm-args (if (stringp vm-args-vec)
                      vm-args-vec
                    (mapconcat #'identity (append vm-args-vec nil) " ")))
         (port (eglot-execute-command
                server
                "vscode.java.startDebugSession"
                nil)))
    (unless main-class
      (user-error "Failed to resolve test mainClass from response: %S" raw-args))
    (dape `(modes (java-ts-mode java-mode)
            host "127.0.0.1"
            port ,port
            :type "java"
            :request "launch"
            :cwd ,cwd
            :mainClass ,main-class
            :projectName ,project-name
            :classPaths ,class-paths
            :modulePaths ,module-paths
            :vmArgs ,vm-args
            :args ,prog-args
            :console "internalConsole"))))

(defun my/java-debug-test-class ()
  "Debug the enclosing JUnit/TestNG test class (or `@Nested' class at point) under `dape'."
  (interactive)
  (let* ((server (or (eglot-current-server)
                     (user-error "No active Eglot server in this buffer")))
         (_ (when (string-match-p "metals"
                                  (string-join (process-command (jsonrpc--process server)) " "))
              (user-error "Buffer is managed by Metals; use Metals test/debug commands instead")))
         (uri (eglot--path-to-uri (buffer-file-name)))
         (test-item (or (my/java--resolve-test-item server uri (line-number-at-pos) nil)
                        (user-error "No JUnit/TestNG test class found in current buffer"))))
    (my/java--launch-test-dape server test-item)))

(defun my/java-debug-test-at-point ()
  "Debug the `@Test' method at point (including inside `@Nested' classes) under `dape'."
  (interactive)
  (let* ((server (or (eglot-current-server)
                     (user-error "No active Eglot server in this buffer")))
         (_ (when (string-match-p "metals"
                                  (string-join (process-command (jsonrpc--process server)) " "))
              (user-error "Buffer is managed by Metals; use Metals test/debug commands instead")))
         (uri (eglot--path-to-uri (buffer-file-name)))
         (test-item (or (my/java--resolve-test-item server uri (line-number-at-pos) t)
                        (user-error "No `@Test' method found at point"))))
    (my/java--launch-test-dape server test-item)))

(defvar my/jdtls-source-cache-dir
  (expand-file-name "~/.workspace/jdt-sources")
  "Directory where `jdt://' class file sources fetched from `jdtls' are cached.")

(defun my/jdtls-uri-to-path (orig-fn uri)
  "Resolve `jdt://' URIs from `jdtls' by fetching class contents into a cached `.java' file."
  (if (string-prefix-p "jdt://" uri)
      (let* ((server (eglot-current-server))
             (filename (replace-regexp-in-string
                        "[^a-zA-Z0-9._-]" "_"
                        (replace-regexp-in-string "^jdt://contents/" "" uri)))
             (short-name (concat (substring filename 0 (min 120 (length filename)))
                                 "_"
                                 (substring (md5 uri) 0 8)
                                 ".java"))
             (cache-path (expand-file-name short-name my/jdtls-source-cache-dir)))
        (unless (file-directory-p my/jdtls-source-cache-dir)
          (make-directory my/jdtls-source-cache-dir t))
        (when (and server (not (file-exists-p cache-path)))
          (let ((contents (jsonrpc-request server :java/classFileContents `(:uri ,uri))))
            (when (stringp contents)
              (with-temp-file cache-path
                (insert contents)))))
        cache-path)
    (funcall orig-fn uri))
)


(defvar my/eglot-only-flymake-modes
  '(c-mode c-ts-mode
    c++-mode c++-ts-mode
    java-mode java-ts-mode
    scala-mode scala-ts-mode)
  "Major modes where `eglot-flymake-backend' should be the sole Flymake backend."
)

(defun my/eglot-setup-flymake ()
  "Use only `eglot-flymake-backend' in managed buffers without `[untrusted-content]' blocks."
  (setq-local untrusted-content nil)
  ;; Remove built-in C/C++/Tree-sitter Flymake backends
  (dolist (backend '(c-ts-mode-flymake
                     c-flymake-gcc
                     flymake-cc))
    (remove-hook 'flymake-diagnostic-functions backend t))
  ;; Register Eglot's backend and restart Flymake cleanly once Eglot is active
  (when (and (fboundp 'eglot-managed-p) (eglot-managed-p))
    (add-hook 'flymake-diagnostic-functions #'eglot-flymake-backend nil t)
    (flymake-mode -1)
    (flymake-mode 1))
)

(dolist (mode my/eglot-only-flymake-modes)
  (add-hook (intern (format "%s-hook" mode)) #'my/eglot-setup-flymake))

(with-eval-after-load 'eglot
  (advice-add 'eglot-uri-to-path :around #'my/jdtls-uri-to-path)
  (add-hook 'eglot-managed-mode-hook
			(lambda ()
			  (when (derived-mode-p my/eglot-only-flymake-modes) (my/eglot-setup-flymake))
			)
  )
)

(add-hook 'find-file-hook
          (lambda ()
            (when (and buffer-file-name
                       (string-prefix-p (file-truename my/jdtls-source-cache-dir)
                                        (file-truename buffer-file-name)))
              (read-only-mode 1)))
)

;; evil keybindings
(with-eval-after-load 'evil
  (add-hook 'eglot-managed-mode-hook
    (lambda ()
      (evil-local-set-key 'normal (kbd "gd") #'xref-find-definitions)
      (evil-local-set-key 'normal (kbd "gr") #'xref-find-references)
      (evil-local-set-key 'normal (kbd "K") #'eldoc-doc-buffer)
      (evil-local-set-key 'normal (kbd "[g") #'flymake-goto-prev-error)
      (evil-local-set-key 'normal (kbd "]g") #'flymake-goto-next-error)
      (evil-local-set-key 'normal (kbd "ga") #'eglot-code-actions)
      (evil-local-set-key 'normal (kbd "rn") #'eglot-rename)
      (evil-local-set-key 'normal (kbd "gs") #'consult-imenu-multi)
      (evil-local-set-key 'normal (kbd "gS") #'xref-find-apropos)
      (evil-local-set-key 'normal (kbd "gi") #'eglot-find-implementation)
      (evil-local-set-key 'normal (kbd "gt") #'eglot-find-typeDefinition)
    )
  )
)

(with-eval-after-load 'general
  (my/leader-keys
    "c"  '(:ignore t :which-key "code / lsp")
    "cf" '(elgot-format-buffer :which-key "format buffer")
    "ch" '(ff-find-other-file :which-key "switch header/source")

    "e"  '(:ignore t :which-key "errors")
    "el" '(consult-flymake :which-key "list buffer diagnostics")

    "d"  '(:ignore t :which-key "debug")
    "db" '(dape-breakpoint-toggle :which-key "toggle breakpoint")
    "dc" '(dape-breakpoint-expresssion :which-key "conditional breakpoint")
    "dl" '(dape-breakpoint-log :which-key "Logpoint")
    "dD" '(dape-breakpoint-remove-all :which-key "Clear all breakpoints")
    "dd" '(dape :which-key "Start / launch debugger")
    "dn" '(dape-next :which-key "step over")
    "di" '(dape-step-in :which-key "step in")
    "do" '(dape-step-out :which-key "step out")
    "dr" '(dape-continue :which-key "continue")
    "de" '(dape-evaluate-expression :which-key "evaluate expression")
    "dq" '(dape-quit :which-key "quit debugger")
	"dm" '(my/java-debug-test-at-point :which-key "test at point")
	"dt" '(my/java-debug-test-class :which-key "test at point")

    ;; metals keys
    "m" '(:ignore t :which-key "metals shit!")
    "mi" '(my/metals-build-import :which-key "import project (BSP)")
    "mc" '(my/metals-build-cascade :which-key "compile cascade")
    "mr" '(my/metals-build-connect :which-key "reconnect BSP")
    "md" '(my/metals-doctor-run :which-key "run doctor")
    "ms" '(sbt-start :which-key "start sbt shell")
  )
)

(provide 'lsp-setup)
