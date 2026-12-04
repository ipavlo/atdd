# Common Lisp

Default runner: **FiveAM** (use Parachute or Rove if the project already does). Optional parameters use `&key` with defaults. Each DSL area gets its own small package, and the specs package reaches them through package-local nicknames. Calls then read like `(shop:login "alice")` and `(catalog:search "dune")`, the Lisp spelling of `shop.login()`. Per-test state (driver, aliases, remembered values) lives in special variables that a test macro binds freshly for each test.

## Layout

```
shop.asd                  ; add a separate "shop/acceptance" system
acceptance/
  packages.lisp
  drivers.lisp            ; layer 3: protocol generics, pending driver, factory
  core.lisp               ; aliases, per-test context, define-acceptance-test
  shop.lisp               ; layer 2: one file + package per DSL area
  catalog.lisp
  specs/                  ; layer 1
    suite.lisp
    login.lisp
    search.lisp
```

```lisp
;;; shop.asd (excerpt)
(defsystem "shop/acceptance"
  :depends-on ("fiveam")          ; add "shop" once an in-process driver needs it
  :pathname "acceptance/"
  :serial t
  :components ((:file "packages") (:file "drivers") (:file "core")
               (:file "shop") (:file "catalog")
               (:module "specs" :serial t
                :components ((:file "suite") (:file "login") (:file "search"))))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run!
                               (uiop:find-symbol* :acceptance :shop-acceptance.specs))))
```

Run with `sbcl --non-interactive --eval '(ql:quickload "shop/acceptance")' --eval '(asdf:test-system "shop/acceptance")'`. Unit tests stay in their own system (e.g. `"shop/tests"`).

## Packages

```lisp
;;; acceptance/packages.lisp
(defpackage #:shop-acceptance.drivers
  (:use #:cl)
  (:export #:driver-register-user #:driver-login #:driver-add-product #:driver-search
           #:driver-not-implemented #:pending-driver #:make-driver))

(defpackage #:shop-acceptance.core
  (:use #:cl)
  (:export #:*driver* #:real-name #:alias-of #:remember #:remembered
           #:with-acceptance-context #:define-acceptance-test))

(defpackage #:shop-acceptance.shop
  (:use #:cl #:shop-acceptance.core #:shop-acceptance.drivers)
  (:export #:register-user #:login #:attempt-login #:confirm-login-rejected))

(defpackage #:shop-acceptance.catalog
  (:use #:cl #:shop-acceptance.core #:shop-acceptance.drivers)
  (:shadow #:search)                    ; domain word wins over CL:SEARCH here
  (:export #:add-product #:search #:confirm-results))

(defpackage #:shop-acceptance.specs
  (:use #:cl)
  (:import-from #:shop-acceptance.core #:define-acceptance-test)
  (:local-nicknames (#:shop #:shop-acceptance.shop)
                    (#:catalog #:shop-acceptance.catalog)))
```

## Driver protocol and pending driver

Generic functions are the driver interface. A real driver is a new class with methods on them.

```lisp
;;; acceptance/drivers.lisp
(in-package #:shop-acceptance.drivers)

(defgeneric driver-register-user (driver username password))
(defgeneric driver-login (driver username password)
  (:documentation "Returns :OK, or a rejection keyword such as :BAD-CREDENTIALS or :LOCKED."))
(defgeneric driver-add-product (driver title price-cents))
(defgeneric driver-search (driver query)
  (:documentation "Returns the list of titles found."))

(define-condition driver-not-implemented (error)
  ((operation :initarg :operation :reader operation))
  (:report (lambda (c s)
             (format s "Protocol driver not implemented yet: ~(~a~)" (operation c)))))

(defclass pending-driver () ())

(macrolet ((pending (name &rest args)
             `(defmethod ,name ((driver pending-driver) ,@args)
                (declare (ignore ,@args))
                (error 'driver-not-implemented :operation ',name))))
  (pending driver-register-user username password)
  (pending driver-login username password)
  (pending driver-add-product title price-cents)
  (pending driver-search query))

(defun make-driver ()
  ;; Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
  (let ((kind (or (uiop:getenv "ACCEPTANCE_DRIVER") "pending")))
    (cond ((string= kind "pending") (make-instance 'pending-driver))
          (t (error "Unknown ACCEPTANCE_DRIVER: ~a" kind)))))
```

## Aliases and per-test context

```lisp
;;; acceptance/core.lisp
(in-package #:shop-acceptance.core)

(defvar *driver*)
(defvar *aliases*)   ; alias -> real value, fresh per test
(defvar *suffix*)
(defvar *state*)     ; per-test memory for DSL areas

(defun real-name (alias)
  "\"alice\" -> \"alice-k3f9x\", stable within one test."
  (or (gethash alias *aliases*)
      (setf (gethash alias *aliases*) (format nil "~a-~a" alias *suffix*))))

(defun alias-of (real)
  "Reverse lookup; NIL if the value belongs to another test."
  (loop for alias being the hash-keys of *aliases* using (hash-value value)
        when (string= value real) return alias))

(defun remembered (key &optional default)
  (gethash key *state* default))

(defun remember (key value)
  (setf (gethash key *state*) value))

(defun random-suffix ()
  (format nil "~(~36r~)" (+ (expt 36 4) (random (* 35 (expt 36 4)) (make-random-state t)))))

(defmacro with-acceptance-context (() &body body)
  `(let ((*driver* (shop-acceptance.drivers:make-driver))
         (*aliases* (make-hash-table :test #'equal))
         (*suffix* (random-suffix))
         (*state* (make-hash-table :test #'equal)))
     ,@body))

(defmacro define-acceptance-test (name description &body body)
  "A FiveAM test that runs BODY with a fresh driver, aliases and DSL state."
  `(fiveam:test ,name ,description
     (with-acceptance-context () ,@body)))
```

## DSL

Checks use `fiveam:is` with domain-level messages. Strict actions signal an error, which FiveAM reports as a failure of that test.

```lisp
;;; acceptance/shop.lisp
(in-package #:shop-acceptance.shop)

(defparameter *default-password* "Secret-123!")

(defun register-user (user &key (password *default-password*))
  (remember (list :password user) password)
  (driver-register-user *driver* (real-name user) password))

(defun attempt-login (user &key password)
  (let* ((pw (or password (remembered (list :password user) *default-password*)))
         (result (driver-login *driver* (real-name user) pw)))
    (remember :last-login (cons user result))
    result))

(defun login (user &key password)
  "Strict: fails the test if the login is rejected."
  (let ((result (attempt-login user :password password)))
    (unless (eq result :ok)
      (error "expected ~a to log in, but was rejected: ~(~a~)" user result))))

(defun confirm-login-rejected (user &optional (reason :bad-credentials))
  (destructuring-bind (&optional who . result) (remembered :last-login)
    (fiveam:is (equal user who) "last login attempt was by ~a, not ~a" who user)
    (fiveam:is (eq reason result) "login of ~a: expected ~(~a~), got ~(~a~)" user reason result)))
```

```lisp
;;; acceptance/catalog.lisp
(in-package #:shop-acceptance.catalog)

(defun add-product (title &key (price 9.99))
  (driver-add-product *driver* (real-name title) (round (* price 100))))

(defun search (query)
  (remember :last-results (driver-search *driver* query)))

(defun confirm-results (&rest expected-titles)
  "Compares only products created by this test."
  (let ((mine (sort (remove nil (mapcar #'alias-of (remembered :last-results))) #'string<))
        (expected (sort (copy-list expected-titles) #'string<)))
    (fiveam:is (equal expected mine) "search results: expected ~s, got ~s" expected mine)))
```

## Tests

Symbols can contain dots, so the example ID can lead the test name.

```lisp
;;; acceptance/specs/suite.lisp
(in-package #:shop-acceptance.specs)
(fiveam:def-suite acceptance :description "Executable acceptance specifications")
```

```lisp
;;; acceptance/specs/search.lisp
(in-package #:shop-acceptance.specs)
(fiveam:in-suite acceptance)

;;; C2 Search the catalog

(define-acceptance-test r3.e1-search-matches-titles-case-insensitively
    "R3.E1 search matches titles case-insensitively"
  (catalog:add-product "Dune")
  (catalog:add-product "Dune Messiah")
  (catalog:add-product "Emma")

  (catalog:search "dune")

  (catalog:confirm-results "Dune" "Dune Messiah"))
```

```lisp
;;; acceptance/specs/login.lisp
(in-package #:shop-acceptance.specs)
(fiveam:in-suite acceptance)

;;; C1 Log in

(define-acceptance-test r1.e2-wrong-password-is-rejected
    "R1.E2 wrong password is rejected"
  (shop:register-user "alice")

  (shop:attempt-login "alice" :password "wrong")

  (shop:confirm-login-rejected "alice" :bad-credentials))
```

Expected first run: every test fails with `Protocol driver not implemented yet: driver-...`. When you add a real driver, remember the specs package doesn't need to change. Only `make-driver` learns a new kind.
