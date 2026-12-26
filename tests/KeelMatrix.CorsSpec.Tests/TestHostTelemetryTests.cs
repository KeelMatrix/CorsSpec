using KeelMatrix.Telemetry;

namespace KeelMatrix.CorsSpec.Tests;

public sealed class TestHostTelemetryTests
{
    [Fact]
    public void Host_disables_reporting_through_the_shared_client()
    {
        var status = RepositoryTelemetry.GetEffectiveStatus(AppContext.BaseDirectory);

        Assert.False(status.IsEnabled);
        Assert.Equal(RepositoryTelemetrySourceKind.ProcessEnvironment, status.WinningSourceKind);
        Assert.Equal("KEELMATRIX_NO_TELEMETRY", status.WinningVariableName);

        var client = new Client("CorsSpec", typeof(CorsVerifier));
        client.TrackActivation();
        client.TrackHeartbeat();
        ValidationTelemetry.VerifyNoWorkers();
    }
}
