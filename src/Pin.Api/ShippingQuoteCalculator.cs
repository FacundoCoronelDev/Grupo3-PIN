namespace Pin.Api;

public record QuoteRequest(decimal WeightKg, decimal DistanceKm);

public record QuoteResponse(decimal Total, string Currency);

public static class ShippingQuoteCalculator
{
    private const decimal BaseRate = 1_000m;
    private const decimal RatePerKg = 200m;
    private const decimal RatePerKm = 100m;
    private const decimal MaxWeightKg = 1_000m;
    private const decimal MaxDistanceKm = 5_000m;

    public static (QuoteResponse? Quote, Dictionary<string, string[]> Errors) Calculate(QuoteRequest request)
    {
        var errors = new Dictionary<string, string[]>();

        if (request.WeightKg is <= 0 or > MaxWeightKg)
        {
            errors["weightKg"] = [$"El peso debe ser mayor que 0 y menor o igual a {MaxWeightKg} kg."];
        }

        if (request.DistanceKm is <= 0 or > MaxDistanceKm)
        {
            errors["distanceKm"] = [$"La distancia debe ser mayor que 0 y menor o igual a {MaxDistanceKm} km."];
        }

        if (errors.Count > 0)
        {
            return (null, errors);
        }

        var total = BaseRate + (request.WeightKg * RatePerKg) + (request.DistanceKm * RatePerKm);
        total = decimal.Round(total, 2, MidpointRounding.AwayFromZero);
        return (new QuoteResponse(total, "ARS"), errors);
    }
}
