# C#

Default runner: **xUnit** (use NUnit or MSTest if the project already does). xUnit creates a new test-class instance per test, so the constructor is the per-test fixture. Optional and named parameters make defaults easy: `await Catalog.AddProduct("Dune", price: 12.50m)`.

## Layout

A separate test project keeps acceptance tests out of the unit-test run:

```
tests/Acceptance/
  Acceptance.csproj          # xunit, references the system's projects only if an in-process driver needs them
  Specs/   LoginSpecs.cs, SearchSpecs.cs                 (layer 1)
  Dsl/     AcceptanceTest.cs, Aliases.cs, Shop.cs, Catalog.cs   (layer 2)
  Drivers/ IShopDriver.cs, PendingDriver.cs, Drivers.cs   (layer 3)
```

Run with `dotnet test tests/Acceptance`.

## Aliases

```csharp
public sealed class Aliases
{
    private readonly string _suffix = Guid.NewGuid().ToString("N")[..5];
    private readonly Dictionary<string, string> _toReal = new();

    /// "alice" -> "alice-k3f9x", stable within one test.
    public string Real(string alias) =>
        _toReal.TryGetValue(alias, out var v) ? v : _toReal[alias] = $"{alias}-{_suffix}";

    /// Reverse lookup; null if the value belongs to another test.
    public string? AliasOf(string real) => _toReal.FirstOrDefault(e => e.Value == real).Key;
}
```

## Driver interface and pending driver

```csharp
public enum LoginRejection { BadCredentials, Locked }
public sealed record LoginResult(bool Ok, LoginRejection? Reason = null);

public interface IShopDriver
{
    Task RegisterUser(string username, string password);
    Task<LoginResult> Login(string username, string password);
    Task AddProduct(string title, long priceCents);
    Task<IReadOnlyList<string>> Search(string query);
}

/// Real drivers extend this and override only what they implement so far.
public class PendingDriver : IShopDriver
{
    private static NotImplementedException Pending(string op) => new($"Protocol driver not implemented yet: {op}");
    public virtual Task RegisterUser(string u, string p) => throw Pending(nameof(RegisterUser));
    public virtual Task<LoginResult> Login(string u, string p) => throw Pending(nameof(Login));
    public virtual Task AddProduct(string t, long c) => throw Pending(nameof(AddProduct));
    public virtual Task<IReadOnlyList<string>> Search(string q) => throw Pending(nameof(Search));
}

public static class Drivers
{
    public static IShopDriver Create() =>
        // Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
        (Environment.GetEnvironmentVariable("ACCEPTANCE_DRIVER") ?? "pending") switch
        {
            "pending" => new PendingDriver(),
            var kind => throw new ArgumentException($"Unknown ACCEPTANCE_DRIVER: {kind}"),
        };
}
```

## DSL

```csharp
public sealed class Shop(IShopDriver driver, Aliases aliases)
{
    public const string DefaultPassword = "Secret-123!";
    private readonly Dictionary<string, string> _passwords = new();
    private (string User, LoginResult Result)? _lastLogin;

    public async Task RegisterUser(string user, string password = DefaultPassword)
    {
        _passwords[user] = password;
        await driver.RegisterUser(aliases.Real(user), password);
    }

    /// Strict: fails the test if the login is rejected.
    public async Task Login(string user, string? password = null)
    {
        var result = await AttemptLogin(user, password);
        Assert.True(result.Ok, $"expected {user} to log in, but was rejected: {result.Reason}");
    }

    public async Task<LoginResult> AttemptLogin(string user, string? password = null)
    {
        var pw = password ?? _passwords.GetValueOrDefault(user, DefaultPassword);
        var result = await driver.Login(aliases.Real(user), pw);
        _lastLogin = (user, result);
        return result;
    }

    public Task ConfirmLoginRejected(string user, LoginRejection reason = LoginRejection.BadCredentials)
    {
        Assert.NotNull(_lastLogin);
        Assert.Equal(user, _lastLogin.Value.User);
        Assert.Equal(new LoginResult(false, reason), _lastLogin.Value.Result);
        return Task.CompletedTask;
    }
}

public sealed class Catalog(IShopDriver driver, Aliases aliases)
{
    private IReadOnlyList<string> _lastResults = [];

    public Task AddProduct(string title, decimal price = 9.99m) =>
        driver.AddProduct(aliases.Real(title), (long)Math.Round(price * 100));

    public async Task Search(string query) => _lastResults = await driver.Search(query);

    /// Compares only products created by this test.
    public Task ConfirmResults(params string[] expectedTitles)
    {
        var mine = _lastResults.Select(aliases.AliasOf).OfType<string>().Order();
        Assert.Equal(expectedTitles.Order(), mine);
        return Task.CompletedTask;
    }
}

public abstract class AcceptanceTest
{
    protected Shop Shop { get; }
    protected Catalog Catalog { get; }

    protected AcceptanceTest()
    {
        var driver = Drivers.Create();
        var aliases = new Aliases();
        Shop = new Shop(driver, aliases);
        Catalog = new Catalog(driver, aliases);
    }
}
```

Checks return `Task` even when synchronous, so every DSL line in a test reads the same (`await ...`).

## Tests

```csharp
[Trait("Capability", "C2 Search the catalog")]
public class SearchSpecs : AcceptanceTest
{
    [Fact(DisplayName = "R3.E1 search matches titles case-insensitively")]
    public async Task SearchMatchesTitlesCaseInsensitively()
    {
        await Catalog.AddProduct("Dune");
        await Catalog.AddProduct("Dune Messiah");
        await Catalog.AddProduct("Emma");

        await Catalog.Search("dune");

        await Catalog.ConfirmResults("Dune", "Dune Messiah");
    }
}

[Trait("Capability", "C1 Log in")]
public class LoginSpecs : AcceptanceTest
{
    [Fact(DisplayName = "R1.E2 wrong password is rejected")]
    public async Task WrongPasswordIsRejected()
    {
        await Shop.RegisterUser("alice");

        await Shop.AttemptLogin("alice", password: "wrong");

        await Shop.ConfirmLoginRejected("alice", LoginRejection.BadCredentials);
    }
}
```

Expected first run: every test fails with `NotImplementedException: Protocol driver not implemented yet: ...`.
