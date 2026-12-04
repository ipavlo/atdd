# Java

Default runner: **JUnit 5** with AssertJ for check messages (plain JUnit assertions are fine if AssertJ isn't there). Java has no default arguments, so give the common case a short overload and put the rest in a small options object with a fluent builder.

## Layout

Use a separate source set so acceptance tests don't run with unit tests.

**Gradle** (`jvm-test-suite`):

```groovy
testing {
    suites {
        acceptanceTest(JvmTestSuite) {
            useJUnitJupiter()
            dependencies { implementation project(); implementation 'org.assertj:assertj-core:3.26.3' }
        }
    }
}
```

Run with `./gradlew acceptanceTest`. Sources go in `src/acceptanceTest/java/`.

**Maven**: put sources in `src/test/java/<base>/acceptance/`, tag the base class `@Tag("acceptance")`, exclude the tag from Surefire by default (`<excludedGroups>acceptance</excludedGroups>`), and add an `acceptance` profile that sets `<groups>acceptance</groups>` and clears `excludedGroups`. Run with `mvn test -Pacceptance`.

```
<root>/acceptance/
  specs/      LoginAcceptanceTest.java, SearchAcceptanceTest.java   (layer 1)
  dsl/        AcceptanceTestCase.java, Aliases.java, Shop.java, Catalog.java  (layer 2)
  drivers/    ShopDriver.java, LoginResult.java, PendingDriver.java, Drivers.java  (layer 3)
```

## Aliases

```java
public final class Aliases {
    private final String suffix = UUID.randomUUID().toString().substring(0, 5);
    private final Map<String, String> toReal = new HashMap<>();

    /** "alice" -> "alice-k3f9x", stable within one test. */
    public String real(String alias) {
        return toReal.computeIfAbsent(alias, a -> a + "-" + suffix);
    }

    /** Reverse lookup; empty if the value belongs to another test. */
    public Optional<String> aliasOf(String real) {
        return toReal.entrySet().stream().filter(e -> e.getValue().equals(real)).map(Map.Entry::getKey).findFirst();
    }
}
```

## Driver interface and pending driver

```java
public record LoginResult(boolean ok, String reason) {
    public static LoginResult accepted() { return new LoginResult(true, null); }
    public static LoginResult rejected(String reason) { return new LoginResult(false, reason); }
}

public interface ShopDriver {
    void registerUser(String username, String password);
    LoginResult login(String username, String password);
    void addProduct(String title, long priceCents);
    List<String> search(String query);
}

/** Real drivers extend this and override only what they implement so far. */
public class PendingDriver implements ShopDriver {
    private static UnsupportedOperationException pending(String op) {
        return new UnsupportedOperationException("Protocol driver not implemented yet: " + op);
    }
    public void registerUser(String u, String p) { throw pending("registerUser"); }
    public LoginResult login(String u, String p) { throw pending("login"); }
    public void addProduct(String t, long c) { throw pending("addProduct"); }
    public List<String> search(String q) { throw pending("search"); }
}

public final class Drivers {
    public static ShopDriver create() {
        // Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
        String kind = Objects.requireNonNullElse(System.getenv("ACCEPTANCE_DRIVER"), "pending");
        return switch (kind) {
            case "pending" -> new PendingDriver();
            default -> throw new IllegalArgumentException("Unknown ACCEPTANCE_DRIVER: " + kind);
        };
    }
}
```

## DSL

```java
public final class Shop {
    static final String DEFAULT_PASSWORD = "Secret-123!";
    private final ShopDriver driver;
    private final Aliases aliases;
    private final Map<String, String> passwords = new HashMap<>();
    private String lastLoginUser;
    private LoginResult lastLogin;

    Shop(ShopDriver driver, Aliases aliases) { this.driver = driver; this.aliases = aliases; }

    public void registerUser(String user) { registerUser(user, DEFAULT_PASSWORD); }

    public void registerUser(String user, String password) {
        passwords.put(user, password);
        driver.registerUser(aliases.real(user), password);
    }

    /** Strict: fails the test if the login is rejected. */
    public void login(String user) {
        LoginResult result = attemptLogin(user, passwords.getOrDefault(user, DEFAULT_PASSWORD));
        assertThat(result.ok()).as("expected %s to log in, but was rejected: %s", user, result.reason()).isTrue();
    }

    public LoginResult attemptLogin(String user, String password) {
        lastLoginUser = user;
        lastLogin = driver.login(aliases.real(user), password);
        return lastLogin;
    }

    public void confirmLoginRejected(String user, String reason) {
        assertThat(lastLoginUser).as("last login attempt").isEqualTo(user);
        assertThat(lastLogin).as("login of %s", user).isEqualTo(LoginResult.rejected(reason));
    }
}

public final class Catalog {
    public record ProductOptions(double price) {
        public static ProductOptions defaults() { return new ProductOptions(9.99); }
        public ProductOptions price(double p) { return new ProductOptions(p); }
    }

    private final ShopDriver driver;
    private final Aliases aliases;
    private List<String> lastResults = List.of();

    Catalog(ShopDriver driver, Aliases aliases) { this.driver = driver; this.aliases = aliases; }

    public void addProduct(String title) { addProduct(title, ProductOptions.defaults()); }

    public void addProduct(String title, ProductOptions options) {
        driver.addProduct(aliases.real(title), Math.round(options.price() * 100));
    }

    public void search(String query) { lastResults = driver.search(query); }

    /** Compares only products created by this test. */
    public void confirmResults(String... expectedTitles) {
        List<String> mine = lastResults.stream().flatMap(t -> aliases.aliasOf(t).stream()).toList();
        assertThat(mine).as("search results").containsExactlyInAnyOrder(expectedTitles);
    }
}
```

Fixture: a base class creates a fresh DSL before each test, so tests can use the fields directly.

```java
@Tag("acceptance")
public abstract class AcceptanceTestCase {
    protected Shop shop;
    protected Catalog catalog;

    @BeforeEach
    void createDsl() {
        ShopDriver driver = Drivers.create();
        Aliases aliases = new Aliases();
        shop = new Shop(driver, aliases);
        catalog = new Catalog(driver, aliases);
    }
}
```

## Tests

```java
@DisplayName("C2 Search the catalog")
class SearchAcceptanceTest extends AcceptanceTestCase {

    @Test
    @DisplayName("R3.E1 search matches titles case-insensitively")
    void searchMatchesTitlesCaseInsensitively() {
        catalog.addProduct("Dune");
        catalog.addProduct("Dune Messiah");
        catalog.addProduct("Emma");

        catalog.search("dune");

        catalog.confirmResults("Dune", "Dune Messiah");
    }
}

@DisplayName("C1 Log in")
class LoginAcceptanceTest extends AcceptanceTestCase {

    @Test
    @DisplayName("R1.E2 wrong password is rejected")
    void wrongPasswordIsRejected() {
        shop.registerUser("alice");

        shop.attemptLogin("alice", "wrong");

        shop.confirmLoginRejected("alice", "badCredentials");
    }
}
```

Use an enum instead of a `String` reason when the analysis lists a closed set of reasons. Expected first run: every test fails with `UnsupportedOperationException: Protocol driver not implemented yet: ...`.
