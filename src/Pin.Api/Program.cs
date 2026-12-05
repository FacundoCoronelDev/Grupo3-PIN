using Pin.Api;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHealthChecks();

var app = builder.Build();

app.MapHealthChecks("/health");
app.MapPost("/cotizaciones", CalculateQuote);
app.MapPost("/quotes", CalculateQuote);

app.Run();

static IResult CalculateQuote(QuoteRequest request)
{
    var (quote, errors) = ShippingQuoteCalculator.Calculate(request);

    if (quote is null)
    {
        return Results.ValidationProblem(errors);
    }

    return Results.Ok(quote);
}

public partial class Program { }
