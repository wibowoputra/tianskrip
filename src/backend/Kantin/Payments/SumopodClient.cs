using System;
using System.Net.Http;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Services;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Options;

namespace Kantin.Web.Kantin.Payments
{
    public class SumopodOptions
    {
        public string BaseUrl { get; set; } = "https://api-pay-sandbox.sumopod.com";
        public string ApiKey { get; set; } = "";
        public bool AllowUnverifiedWebhook { get; set; } = false;
    }

    public record SumopodPaymentRequest(string OrderId, int Amount, string SuccessReturnUrl, string CancelReturnUrl);

    public record SumopodPayment(string PaymentId, string PaymentLinkUrl, string Status, DateTimeOffset? ExpiresAt);

    public class SumopodClient
    {
        private readonly HttpClient _http;
        private readonly SumopodOptions _options;

        public SumopodClient(HttpClient http, IOptions<SumopodOptions> options)
        {
            _http = http;
            _options = options.Value;
        }

        public async Task<SumopodPayment> CreatePaymentAsync(SumopodPaymentRequest request, CancellationToken ct)
        {
            if (string.IsNullOrWhiteSpace(_options.ApiKey))
            {
                throw new KantinException(503, "Sumopod API key belum dikonfigurasi");
            }

            var body = new
            {
                order_id = request.OrderId,
                amount = request.Amount,
                currency = "IDR",
                expires_in_hours = 1,
                success_return_url = request.SuccessReturnUrl,
                cancel_return_url = request.CancelReturnUrl,
                payment_method_type_code = "QRIS",
            };

            using var message = new HttpRequestMessage(HttpMethod.Post, "api/v1/payments")
            {
                Content = System.Net.Http.Json.JsonContent.Create(body),
            };
            message.Headers.Add("X-Api-Key", _options.ApiKey);

            using var response = await _http.SendAsync(message, ct);
            var raw = await response.Content.ReadAsStringAsync(ct);

            if (!response.IsSuccessStatusCode)
            {
                throw new KantinException(502, $"Sumopod menolak pembuatan pembayaran ({(int)response.StatusCode})");
            }

            using var json = JsonDocument.Parse(raw);
            var root = json.RootElement;
            DateTimeOffset? expiresAt = root.TryGetProperty("expires_at", out var exp) && exp.ValueKind == JsonValueKind.String
                ? DateTimeOffset.Parse(exp.GetString()!)
                : null;

            return new SumopodPayment(
                root.GetProperty("payment_id").GetString()!,
                root.GetProperty("payment_link_url").GetString()!,
                root.GetProperty("status").GetString()!,
                expiresAt);
        }
    }

    public class SumopodWebhookVerifier
    {
        private readonly SumopodOptions _options;

        public SumopodWebhookVerifier(IOptions<SumopodOptions> options)
        {
            _options = options.Value;
        }

        public bool IsValid(IHeaderDictionary headers, string rawBody)
        {
            return _options.AllowUnverifiedWebhook;
        }
    }
}
