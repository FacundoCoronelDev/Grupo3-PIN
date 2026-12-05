using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

namespace Pin.Api.IntegrationTests;

public class ApiEndpointsTests(WebApplicationFactory<Program> factory) : IClassFixture<WebApplicationFactory<Program>>
{
    [Fact]
    public async Task GetHealth_ReturnsOk()
    {
        using var client = factory.CreateClient();
        using var response = await client.GetAsync("/health");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.Equal("Healthy", await response.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task PostQuote_WithValidInput_ReturnsQuote()
    {
        using var client = factory.CreateClient();
        using var response = await client.PostAsJsonAsync("/quotes", new { weightKg = 2.5m, distanceKm = 10m });

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var quote = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(2_500m, quote.GetProperty("total").GetDecimal());
        Assert.Equal("ARS", quote.GetProperty("currency").GetString());
    }

    [Fact]
    public async Task GetMetrics_ReturnsPrometheusText()
    {
        using var client = factory.CreateClient();
        using var healthResponse = await client.GetAsync("/health");
        using var quoteResponse = await client.PostAsJsonAsync("/quotes", new { weightKg = 2.5m, distanceKm = 10m });

        using var response = await client.GetAsync("/metrics");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var body = await response.Content.ReadAsStringAsync();
        Assert.Contains("http_requests_received_total", body);
        Assert.Contains("pin_quotes_total{result=\"ok\"}", body);
    }

    [Theory]
    [InlineData(0, 10, "weightKg", "Weight must be greater than 0 and no more than 1000 kg.")]
    [InlineData(2, 0, "distanceKm", "Distance must be greater than 0 and no more than 5000 km.")]
    public async Task PostQuote_WithInvalidInput_ReturnsBadRequest(
        int weightKg, int distanceKm, string invalidField, string expectedMessage)
    {
        using var client = factory.CreateClient();
        using var response = await client.PostAsJsonAsync("/quotes", new { weightKg, distanceKm });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(400, problem.GetProperty("status").GetInt32());
        var fieldErrors = problem.GetProperty("errors").GetProperty(invalidField);
        Assert.Equal(expectedMessage, Assert.Single(fieldErrors.EnumerateArray()).GetString());
    }
}
