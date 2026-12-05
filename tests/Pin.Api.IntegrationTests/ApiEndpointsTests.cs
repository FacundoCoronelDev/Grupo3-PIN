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

    [Theory]
    [InlineData("/cotizaciones")]
    [InlineData("/quotes")]
    public async Task PostQuote_WithValidInput_ReturnsQuote(string path)
    {
        using var client = factory.CreateClient();
        using var response = await client.PostAsJsonAsync(path, new { weightKg = 2.5m, distanceKm = 10m });

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var quote = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(2_500m, quote.GetProperty("total").GetDecimal());
        Assert.Equal("ARS", quote.GetProperty("currency").GetString());
    }

    [Fact]
    public async Task PostQuote_WithInvalidInput_ReturnsBadRequest()
    {
        using var client = factory.CreateClient();
        using var response = await client.PostAsJsonAsync("/cotizaciones", new { weightKg = 0m, distanceKm = 10m });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(400, problem.GetProperty("status").GetInt32());
        var weightErrors = problem.GetProperty("errors").GetProperty("weightKg");
        Assert.Equal(1, weightErrors.GetArrayLength());
    }
}
