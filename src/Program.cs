using System.Security.Cryptography.X509Certificates;
using OpenTelemetry.Logs;
using OpenTelemetry;
using OpenTelemetry.Exporter;
using OpenTelemetry.Metrics;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHealthChecks();
if (builder.Configuration["PF_TELEMETRY"] == "mtls")
{
    // Short-lived credentials issued for this workload. Never use machine-wide trust
    // or application-supplied OTLP destinations for the protected collector.
    const string path = "/var/run/pf-otlp/";
    var client = X509Certificate2.CreateFromPemFile(path + "tls.crt", path + "tls.key");
    var authority = X509Certificate2.CreateFromPem(File.ReadAllText(path + "ca.crt"));
    void Configure(OtlpExporterOptions options)
    {
        options.Protocol = OtlpExportProtocol.Grpc;
        options.Endpoint = new Uri("https://otel-hello-world.observability.svc.cluster.local:4317");
        options.HttpClientFactory = () => new HttpClient(new SocketsHttpHandler
        {
            UseProxy = false,
            AllowAutoRedirect = false,
            SslOptions = new()
            {
                ClientCertificates = new() { client },
                CertificateChainPolicy = new()
                {
                    TrustMode = X509ChainTrustMode.CustomRootTrust,
                    CustomTrustStore = { authority },
                    RevocationMode = X509RevocationMode.NoCheck
                }
            }
        });
    }

    builder.Services.AddOpenTelemetry()
        .ConfigureResource(r => r.AddService("hello-world"))
        .WithMetrics(m => m.AddAspNetCoreInstrumentation().AddOtlpExporter(Configure))
        .WithTracing(t => t.AddAspNetCoreInstrumentation(o =>
            o.Filter = context => context.Request.Path == "/").AddOtlpExporter(Configure));
    builder.Logging.AddOpenTelemetry(o => o.AddOtlpExporter(Configure));
}
else if (builder.Configuration["PF_TELEMETRY"] == "enabled")
{
    builder.Services.AddOpenTelemetry()
        .ConfigureResource(r => r.AddService("hello-world"))
        .WithMetrics(m => m.AddAspNetCoreInstrumentation())
        .WithTracing(t => t.AddAspNetCoreInstrumentation(o =>
            o.Filter = context => context.Request.Path == "/"))
        .UseOtlpExporter(OtlpExportProtocol.Grpc,
            new Uri("http://otel-collector.observability.svc.cluster.local:4317"));
}

var app = builder.Build();
app.MapGet("/", (HttpContext context) =>
{
    context.Response.Headers["X-Hello-Release"] = "instrumented";
    app.Logger.LogInformation("Serving the greeting");
    // The container check and the live cluster test both expect this exact text.
    return "Hello, World!";
});
app.MapHealthChecks("/healthz");
app.Run();
