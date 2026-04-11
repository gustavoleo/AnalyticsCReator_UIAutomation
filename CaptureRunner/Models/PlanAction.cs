using System.Text.Json.Serialization;

namespace CaptureRunner.Models;

public sealed class PlanAction
{
    [JsonPropertyName("kind")]
    public PlanActionKind Kind { get; set; }

    [JsonPropertyName("name")]
    public string? Name { get; set; }

    [JsonPropertyName("automation_id")]
    public string? AutomationId { get; set; }

    [JsonPropertyName("control_type")]
    public string? ControlType { get; set; }

    [JsonPropertyName("required")]
    public bool Required { get; set; } = true;

    [JsonPropertyName("timeout_ms")]
    public int? TimeoutMs { get; set; }
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum PlanActionKind
{
    Invoke,
    WaitForElement,
    Delay
}
