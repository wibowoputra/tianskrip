using System;
using System.Threading;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Services;
using Microsoft.AspNetCore.Mvc;

namespace Kantin.Web.Kantin.Api
{
    public abstract class KantinApiController : Controller
    {
        protected async Task<IActionResult> Run(Func<CancellationToken, Task<object>> action)
        {
            try
            {
                return Ok(await action(HttpContext.RequestAborted));
            }
            catch (KantinException ex)
            {
                return StatusCode(ex.StatusCode, new { error = ex.Message });
            }
        }
    }
}
