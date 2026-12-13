using OpenTelemetry;
using OpenTelemetry.Exporter;
using OpenTelemetry.Metrics;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHealthChecks();
if (builder.Configuration["PF_TELEMETRY"] == "enabled")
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
    return "Hello, World!";
});
app.MapHealthChecks("/healthz");
app.Run();
