using System;
using System.Collections.Generic;
using System.Configuration;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Extensions.Configuration;

namespace BobsBookstoreClassic.Data
{
    public sealed class BookstoreConfiguration
    {
        private static readonly Lazy<BookstoreConfiguration> Lazy = new Lazy<BookstoreConfiguration>(() => new BookstoreConfiguration());
        private static BookstoreConfiguration Instance => Lazy.Value;

        private readonly Dictionary<string, string> _appSettings = new Dictionary<string, string>();
        private readonly Dictionary<string, string> _connectionStrings = new Dictionary<string, string>();
        // PORT-TODO
        // {"was": "System.Configuration.ConfigurationManager", "note": "Kept on ConfigurationManager as a stop-gap (per customer instruction). On .NET it reads only <Host>.dll.config, never web.config: add every appSettings key (Services/*, Files/*, Authentication/Cognito/*) and the BookstoreDatabaseConnection connection string to the Bookstore.Web App.config, or rework this class over IConfiguration (e.g. a static Configure(IConfiguration) called from Program.cs) while keeping the Environment.GetEnvironmentVariable overrides.", "files": ["Bookstore.Web/App.config", "Bookstore.Web/Program.cs"]}
        private BookstoreConfiguration()
        {
            foreach (string key in ConfigurationManager.AppSettings)
            {
                _appSettings[key] = ConfigurationManager.AppSettings[key];
                if (Environment.GetEnvironmentVariable(key) != null)
                {
                    _appSettings[key] = Environment.GetEnvironmentVariable(key);
                }
            }

            foreach (ConnectionStringSettings connectionStringSettings in ConfigurationManager.ConnectionStrings)
            {
                _connectionStrings[connectionStringSettings.Name] = connectionStringSettings.ConnectionString;
            }
        }

        /// <summary>
        /// Loads the settings of the "AppSettings" section and the "ConnectionStrings" section of
        /// the host's IConfiguration, on top of what ConfigurationManager supplied. An environment
        /// variable named after an app setting key still overrides its value, as in the original.
        /// </summary>
        public static void Configure(IConfiguration configuration)
        {
            if (configuration == null)
            {
                throw new ArgumentNullException(nameof(configuration));
            }

            foreach (var setting in configuration.GetSection("AppSettings").GetChildren())
            {
                var key = setting.Key;
                Instance._appSettings[key] = setting.Value;
                if (Environment.GetEnvironmentVariable(key) != null)
                {
                    Instance._appSettings[key] = Environment.GetEnvironmentVariable(key);
                }
            }

            foreach (var connectionString in configuration.GetSection("ConnectionStrings").GetChildren())
            {
                Instance._connectionStrings[connectionString.Key] = connectionString.Value;
            }
        }

        public static void AddSetting(string key, string value)
        {
            Instance._appSettings[key] = value;
        }

        public static string GetSetting(string key)
        {
            return Instance._appSettings[key];
        }

        public static T GetSetting<T>(string key)
        {
            var value = Instance._appSettings[key];
            return (T)Convert.ChangeType(value, typeof(T));
        }

        public static void AddConnectionString(string key, string value)
        {
            Instance._connectionStrings[key] = value;
        }

        public static string GetConnectionString(string key)
        {
            return Instance._connectionStrings[key];
        }
    }
}
