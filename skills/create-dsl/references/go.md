# Go

Default runner: the standard **`testing`** package. The DSL holds the `*testing.T` and calls `t.Fatalf` on errors and failed checks, so tests contain no `if err != nil`. Optional parameters use functional options.

## Layout

```
acceptance/
  specs/      login_test.go, search_test.go           (layer 1, package specs)
  dsl/        dsl.go, aliases.go, shop.go, catalog.go  (layer 2)
  drivers/    driver.go, pending.go, factory.go        (layer 3)
```

Put `//go:build acceptance` at the top of every file in `specs/` so `go test ./...` skips them. Run with `go test -tags acceptance ./acceptance/...`.

## Aliases

```go
package dsl

type Aliases struct {
	suffix string
	toReal map[string]string
}

func NewAliases() *Aliases {
	b := make([]byte, 3)
	_, _ = rand.Read(b)
	return &Aliases{suffix: hex.EncodeToString(b)[:5], toReal: map[string]string{}}
}

// Real maps "alice" -> "alice-k3f9x", stable within one test.
func (a *Aliases) Real(alias string) string {
	if v, ok := a.toReal[alias]; ok {
		return v
	}
	v := alias + "-" + a.suffix
	a.toReal[alias] = v
	return v
}

// AliasOf is the reverse lookup; ok is false if the value belongs to another test.
func (a *Aliases) AliasOf(real string) (string, bool) {
	for alias, v := range a.toReal {
		if v == real {
			return alias, true
		}
	}
	return "", false
}
```

## Driver interface and pending driver

```go
package drivers

type LoginResult struct {
	OK     bool
	Reason string // "badCredentials", "locked"
}

type ShopDriver interface {
	RegisterUser(ctx context.Context, username, password string) error
	Login(ctx context.Context, username, password string) (LoginResult, error)
	AddProduct(ctx context.Context, title string, priceCents int64) error
	Search(ctx context.Context, query string) ([]string, error)
}

var ErrNotImplemented = errors.New("protocol driver not implemented yet")

type Pending struct{}

func pending(op string) error { return fmt.Errorf("%w: %s", ErrNotImplemented, op) }

func (Pending) RegisterUser(context.Context, string, string) error { return pending("RegisterUser") }
func (Pending) Login(context.Context, string, string) (LoginResult, error) {
	return LoginResult{}, pending("Login")
}
func (Pending) AddProduct(context.Context, string, int64) error { return pending("AddProduct") }
func (Pending) Search(context.Context, string) ([]string, error) { return nil, pending("Search") }

func New() (ShopDriver, error) {
	// Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
	switch kind := cmp.Or(os.Getenv("ACCEPTANCE_DRIVER"), "pending"); kind {
	case "pending":
		return Pending{}, nil
	default:
		return nil, fmt.Errorf("unknown ACCEPTANCE_DRIVER: %s", kind)
	}
}
```

## DSL

```go
package dsl

type DSL struct {
	Shop    *Shop
	Catalog *Catalog
}

// New gives each test a fresh DSL with its own aliases.
func New(t *testing.T) *DSL {
	t.Helper()
	d, err := drivers.New()
	if err != nil {
		t.Fatal(err)
	}
	a := NewAliases()
	ctx := t.Context()
	return &DSL{
		Shop:    &Shop{t: t, ctx: ctx, d: d, a: a, passwords: map[string]string{}},
		Catalog: &Catalog{t: t, ctx: ctx, d: d, a: a},
	}
}

const DefaultPassword = "Secret-123!"

type Shop struct {
	t         *testing.T
	ctx       context.Context
	d         drivers.ShopDriver
	a         *Aliases
	passwords map[string]string
	lastUser  string
	lastLogin drivers.LoginResult
}

type UserOption func(*userOpts)
type userOpts struct{ password string }

func Password(p string) UserOption { return func(o *userOpts) { o.password = p } }

func (s *Shop) RegisterUser(user string, opts ...UserOption) {
	s.t.Helper()
	o := userOpts{password: DefaultPassword}
	for _, opt := range opts {
		opt(&o)
	}
	s.passwords[user] = o.password
	if err := s.d.RegisterUser(s.ctx, s.a.Real(user), o.password); err != nil {
		s.t.Fatalf("register %s: %v", user, err)
	}
}

// Login is strict: it fails the test if the login is rejected.
func (s *Shop) Login(user string, opts ...UserOption) {
	s.t.Helper()
	if r := s.AttemptLogin(user, opts...); !r.OK {
		s.t.Fatalf("expected %s to log in, but was rejected: %s", user, r.Reason)
	}
}

func (s *Shop) AttemptLogin(user string, opts ...UserOption) drivers.LoginResult {
	s.t.Helper()
	o := userOpts{password: cmp.Or(s.passwords[user], DefaultPassword)}
	for _, opt := range opts {
		opt(&o)
	}
	r, err := s.d.Login(s.ctx, s.a.Real(user), o.password)
	if err != nil {
		s.t.Fatalf("login %s: %v", user, err)
	}
	s.lastUser, s.lastLogin = user, r
	return r
}

func (s *Shop) ConfirmLoginRejected(user, reason string) {
	s.t.Helper()
	if s.lastUser != user || s.lastLogin != (drivers.LoginResult{OK: false, Reason: reason}) {
		s.t.Fatalf("expected login of %s to be rejected (%s), got %+v for %s", user, reason, s.lastLogin, s.lastUser)
	}
}

type Catalog struct {
	t           *testing.T
	ctx         context.Context
	d           drivers.ShopDriver
	a           *Aliases
	lastResults []string
}

type ProductOption func(*productOpts)
type productOpts struct{ priceCents int64 }

func Price(p float64) ProductOption { return func(o *productOpts) { o.priceCents = int64(math.Round(p * 100)) } }

func (c *Catalog) AddProduct(title string, opts ...ProductOption) {
	c.t.Helper()
	o := productOpts{priceCents: 999}
	for _, opt := range opts {
		opt(&o)
	}
	if err := c.d.AddProduct(c.ctx, c.a.Real(title), o.priceCents); err != nil {
		c.t.Fatalf("add product %s: %v", title, err)
	}
}

func (c *Catalog) Search(query string) {
	c.t.Helper()
	r, err := c.d.Search(c.ctx, query)
	if err != nil {
		c.t.Fatalf("search %q: %v", query, err)
	}
	c.lastResults = r
}

// ConfirmResults compares only products created by this test.
func (c *Catalog) ConfirmResults(expected ...string) {
	c.t.Helper()
	var mine []string
	for _, r := range c.lastResults {
		if alias, ok := c.a.AliasOf(r); ok {
			mine = append(mine, alias)
		}
	}
	slices.Sort(mine)
	want := slices.Sorted(slices.Values(expected))
	if !slices.Equal(mine, want) {
		c.t.Fatalf("search results: want %v, got %v", want, mine)
	}
}
```

## Tests

```go
//go:build acceptance

package specs

// C2 Search the catalog

func TestR3E1_SearchMatchesTitlesCaseInsensitively(t *testing.T) {
	t.Parallel()
	catalog := dsl.New(t).Catalog

	catalog.AddProduct("Dune")
	catalog.AddProduct("Dune Messiah")
	catalog.AddProduct("Emma")

	catalog.Search("dune")

	catalog.ConfirmResults("Dune", "Dune Messiah")
}

// C1 Log in

func TestR1E2_WrongPasswordIsRejected(t *testing.T) {
	t.Parallel()
	shop := dsl.New(t).Shop

	shop.RegisterUser("alice")

	shop.AttemptLogin("alice", dsl.Password("wrong"))

	shop.ConfirmLoginRejected("alice", "badCredentials")
}
```

`t.Context()` needs Go 1.24+. On older versions, use `context.Background()`. Expected first run: every test fails with `protocol driver not implemented yet: ...`.
