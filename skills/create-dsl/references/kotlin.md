# Kotlin

Default runner: **JUnit 5** (use Kotest if the project already does). Named and default arguments make optional parameters easy: `catalog.addProduct("Dune", price = 12.50)`.

## Layout

Separate Gradle test suite (`build.gradle.kts`):

```kotlin
testing {
    suites {
        register<JvmTestSuite>("acceptanceTest") {
            useJUnitJupiter()
            dependencies { implementation(project()) }
        }
    }
}
```

Run with `./gradlew acceptanceTest`. Sources go in `src/acceptanceTest/kotlin/acceptance/{specs,dsl,drivers}`.

## Aliases

```kotlin
class Aliases {
    private val suffix = UUID.randomUUID().toString().take(5)
    private val toReal = mutableMapOf<String, String>()

    /** "alice" -> "alice-k3f9x", stable within one test. */
    fun real(alias: String): String = toReal.getOrPut(alias) { "$alias-$suffix" }

    /** Reverse lookup; null if the value belongs to another test. */
    fun aliasOf(real: String): String? = toReal.entries.firstOrNull { it.value == real }?.key
}
```

## Driver interface and pending driver

```kotlin
enum class LoginRejection { BAD_CREDENTIALS, LOCKED }

sealed interface LoginResult {
    data object Accepted : LoginResult
    data class Rejected(val reason: LoginRejection) : LoginResult
}

interface ShopDriver {
    fun registerUser(username: String, password: String)
    fun login(username: String, password: String): LoginResult
    fun addProduct(title: String, priceCents: Long)
    fun search(query: String): List<String>
}

/** Real drivers extend this and override only what they implement so far. */
open class PendingDriver : ShopDriver {
    private fun pending(op: String): Nothing = throw NotImplementedError("Protocol driver not implemented yet: $op")
    override fun registerUser(username: String, password: String) = pending("registerUser")
    override fun login(username: String, password: String) = pending("login")
    override fun addProduct(title: String, priceCents: Long) = pending("addProduct")
    override fun search(query: String) = pending("search")
}

// Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
fun createDriver(): ShopDriver = when (val kind = System.getenv("ACCEPTANCE_DRIVER") ?: "pending") {
    "pending" -> PendingDriver()
    else -> error("Unknown ACCEPTANCE_DRIVER: $kind")
}
```

## DSL

```kotlin
const val DEFAULT_PASSWORD = "Secret-123!"

class Shop internal constructor(private val driver: ShopDriver, private val aliases: Aliases) {
    private val passwords = mutableMapOf<String, String>()
    private var lastLogin: Pair<String, LoginResult>? = null

    fun registerUser(user: String, password: String = DEFAULT_PASSWORD) {
        passwords[user] = password
        driver.registerUser(aliases.real(user), password)
    }

    /** Strict: fails the test if the login is rejected. */
    fun login(user: String, password: String? = null) {
        val result = attemptLogin(user, password)
        check(result == LoginResult.Accepted) { "expected $user to log in, but was $result" }
    }

    fun attemptLogin(user: String, password: String? = null): LoginResult {
        val pw = password ?: passwords[user] ?: DEFAULT_PASSWORD
        return driver.login(aliases.real(user), pw).also { lastLogin = user to it }
    }

    fun confirmLoginRejected(user: String, reason: LoginRejection = LoginRejection.BAD_CREDENTIALS) {
        val (who, result) = lastLogin ?: error("no login attempt recorded")
        assertEquals(user, who, "last login attempt")
        assertEquals(LoginResult.Rejected(reason), result, "login of $user")
    }
}

class Catalog internal constructor(private val driver: ShopDriver, private val aliases: Aliases) {
    private var lastResults: List<String> = emptyList()

    fun addProduct(title: String, price: Double = 9.99) =
        driver.addProduct(aliases.real(title), Math.round(price * 100))

    fun search(query: String) { lastResults = driver.search(query) }

    /** Compares only products created by this test. */
    fun confirmResults(vararg expectedTitles: String) {
        val mine = lastResults.mapNotNull(aliases::aliasOf).sorted()
        assertEquals(expectedTitles.sorted(), mine, "search results")
    }
}

/** Base class: a fresh DSL per test (JUnit creates a new instance per test method). */
abstract class AcceptanceTest {
    private val driver = createDriver()
    private val aliases = Aliases()
    protected val shop = Shop(driver, aliases)
    protected val catalog = Catalog(driver, aliases)
}
```

## Tests

Backtick names let the test name be the example itself.

```kotlin
class SearchAcceptanceTest : AcceptanceTest() {
    @Test
    fun `R3·E1 search matches titles case-insensitively`() {
        catalog.addProduct("Dune")
        catalog.addProduct("Dune Messiah")
        catalog.addProduct("Emma")

        catalog.search("dune")

        catalog.confirmResults("Dune", "Dune Messiah")
    }
}

class LoginAcceptanceTest : AcceptanceTest() {
    @Test
    fun `R1·E2 wrong password is rejected`() {
        shop.registerUser("alice")

        shop.attemptLogin("alice", password = "wrong")

        shop.confirmLoginRejected("alice", LoginRejection.BAD_CREDENTIALS)
    }
}
```

The JVM doesn't allow `.` in backtick names, so write the ID as `R3·E1` or `R3_E1`, or put it in `@DisplayName`. Expected first run: every test fails with `NotImplementedError: Protocol driver not implemented yet: ...`.
