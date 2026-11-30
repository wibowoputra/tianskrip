using System;

namespace Kantin.Web.Kantin.Services
{
    public class KantinException : Exception
    {
        public KantinException(int statusCode, string message) : base(message)
        {
            StatusCode = statusCode;
        }

        public int StatusCode { get; }
    }
}
