using System.Collections;
using System.Reflection;
using System.Runtime.CompilerServices;
using KeelMatrix.Telemetry;

namespace KeelMatrix.CorsSpec;

internal static class ValidationTelemetry
{
    private const string OptOut = "KEELMATRIX_NO_TELEMETRY";
    private const BindingFlags StaticInternal = BindingFlags.Static | BindingFlags.NonPublic;

    [ModuleInitializer]
    internal static void Initialize()
    {
        // IDE, filtered test and standalone consumer runs have no parent script.
        if (Environment.GetEnvironmentVariable("CORSSPEC_VALIDATION") != "1" &&
            Environment.GetEnvironmentVariable("GITHUB_ACTIONS") != "true")
        {
            Environment.SetEnvironmentVariable(OptOut, "1");
            Environment.SetEnvironmentVariable("KEELMATRIX_TELEMETRY", null);
        }

        var status = RepositoryTelemetry.GetEffectiveStatus(AppContext.BaseDirectory);
        if (status.IsEnabled || status.Scope != RepositoryTelemetryScope.ProcessEnvironment ||
            status.WinningVariableName != OptOut || Environment.GetEnvironmentVariable(OptOut) != "1" ||
            Environment.GetEnvironmentVariable("KEELMATRIX_TELEMETRY") is not null)
        {
            throw new InvalidOperationException("Validation requires KEELMATRIX_NO_TELEMETRY=1 without KEELMATRIX_TELEMETRY.");
        }

        // The pinned client has no public process switch. Keep the worker and its
        // queue disabled even if another test changes the environment later.
        var config = typeof(Client).Assembly.GetType("KeelMatrix.Telemetry.TelemetryConfig", throwOnError: true)!;
        var disable = config.GetMethod("DisableTelemetryForCurrentProcess", StaticInternal)
            ?? throw new MissingMethodException(config.FullName, "DisableTelemetryForCurrentProcess");
        disable.Invoke(null, null);
    }

    internal static void VerifyNoWorkers()
    {
        var registry = typeof(Client).Assembly.GetType(
            "KeelMatrix.Telemetry.Infrastructure.TelemetryWorkerRegistry", throwOnError: true)!;
        if (registry.GetField("Workers", StaticInternal)?.GetValue(null) is not ICollection { Count: 0 })
        {
            throw new InvalidOperationException("A telemetry worker was started during validation.");
        }
    }
}
