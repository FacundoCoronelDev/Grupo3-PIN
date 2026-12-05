using Xunit;

namespace Pin.Api.UnitTests;

public class ShippingQuoteCalculatorTests
{
    [Fact]
    public void Calculate_AddsBaseRateAndChargesForWeightAndDistance()
    {
        var (quote, errors) = ShippingQuoteCalculator.Calculate(new QuoteRequest(2.5m, 10m));

        Assert.Equal(new QuoteResponse(2_500m, "ARS"), quote);
        Assert.Empty(errors);
    }

    [Fact]
    public void Calculate_RoundsHalfCentUp()
    {
        var (quote, errors) = ShippingQuoteCalculator.Calculate(new QuoteRequest(1m, 0.12345m));

        Assert.Equal(new QuoteResponse(1_212.35m, "ARS"), quote);
        Assert.Empty(errors);
    }

    [Fact]
    public void Calculate_AcceptsMaximumWeightAndDistance()
    {
        var (quote, errors) = ShippingQuoteCalculator.Calculate(new QuoteRequest(1_000m, 5_000m));

        Assert.Equal(new QuoteResponse(701_000m, "ARS"), quote);
        Assert.Empty(errors);
    }

    [Theory]
    [InlineData(0, 10, "weightKg")]
    [InlineData(-1, 10, "weightKg")]
    [InlineData(1_001, 10, "weightKg")]
    [InlineData(2, 0, "distanceKm")]
    [InlineData(2, -1, "distanceKm")]
    [InlineData(2, 5_001, "distanceKm")]
    public void Calculate_RejectsInvalidInput(int weightKg, int distanceKm, string invalidField)
    {
        var (quote, errors) = ShippingQuoteCalculator.Calculate(new QuoteRequest(weightKg, distanceKm));

        Assert.Null(quote);
        Assert.Equal(invalidField, Assert.Single(errors).Key);
    }

    [Fact]
    public void Calculate_ReportsBothErrorsWhenBothFieldsAreInvalid()
    {
        var (quote, errors) = ShippingQuoteCalculator.Calculate(new QuoteRequest(0m, 0m));

        Assert.Null(quote);
        Assert.Equal(2, errors.Count);
        Assert.Contains("weightKg", errors.Keys);
        Assert.Contains("distanceKm", errors.Keys);
    }
}
