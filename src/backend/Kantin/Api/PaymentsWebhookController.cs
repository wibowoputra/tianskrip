using System.IO;
using System.Text.Json;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Payments;
using Kantin.Web.Kantin.Services;
using Microsoft.AspNetCore.Mvc;

namespace Kantin.Web.Kantin.Api
{
    [ApiController]
    [Route("api/v1/payments")]
    public class PaymentsWebhookController : KantinApiController
    {
        private readonly SumopodWebhookVerifier _verifier;
        private readonly OrderService _orders;

        public PaymentsWebhookController(SumopodWebhookVerifier verifier, OrderService orders)
        {
            _verifier = verifier;
            _orders = orders;
        }

        [HttpPost("webhook/sumopod")]
        public async Task<IActionResult> Sumopod()
        {
            using var reader = new StreamReader(Request.Body);
            var rawBody = await reader.ReadToEndAsync(HttpContext.RequestAborted);

            if (!_verifier.IsValid(Request.Headers, rawBody))
            {
                return Unauthorized(new { error = "Tanda tangan webhook tidak valid" });
            }

            using var json = JsonDocument.Parse(rawBody);
            var root = json.RootElement;
            var orderId = root.GetProperty("order_id").GetString()!;
            var status = root.GetProperty("status").GetString()!;
            var paymentId = root.TryGetProperty("payment_id", out var pid) ? pid.GetString() : null;

            return await Run(ct => ApplyAsync(orderId, status, paymentId, ct));
        }

        private async Task<object> ApplyAsync(string orderId, string status, string? paymentId, System.Threading.CancellationToken ct)
        {
            await _orders.ApplyPaymentStatusAsync(orderId, status, paymentId, ct);
            return new { ok = true };
        }
    }
}
