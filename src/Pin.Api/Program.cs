using Pin.Api;
using Prometheus;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHealthChecks();

var app = builder.Build();

app.UseHttpMetrics();

app.MapHealthChecks("/health");
app.MapPost("/quotes", CalculateQuote);
app.MapMetrics();

app.Run();

static IResult CalculateQuote(QuoteRequest request)
{
    var (quote, errors) = ShippingQuoteCalculator.Calculate(request);

    if (quote is null)
    {
        AppMetrics.QuotesTotal.WithLabels("invalid").Inc();
        return Results.ValidationProblem(errors);
    }

    AppMetrics.QuotesTotal.WithLabels("ok").Inc();
    return Results.Ok(quote);
}

public partial class Program { }
