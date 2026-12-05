using Prometheus;

namespace Pin.Api;

public static class AppMetrics
{
    public static readonly Counter QuotesTotal = Metrics.CreateCounter(
        "pin_quotes_total",
        "Quotes processed, by result.",
        new CounterConfiguration { LabelNames = ["result"] });
}
