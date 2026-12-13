namespace Bookstore.Data
{
    /// <summary>
    /// Builds ILIKE patterns for "contains" filters. SQL Server's default collation compared text without regard
    /// to case, so the PostgreSQL version uses ILIKE, and escapes the pattern characters in the user's text.
    /// </summary>
    internal static class LikePattern
    {
        public const string EscapeCharacter = "\\";

        public static string Contains(string text)
        {
            var escaped = text.Replace("\\", "\\\\").Replace("%", "\\%").Replace("_", "\\_");
            return "%" + escaped + "%";
        }
    }
}
