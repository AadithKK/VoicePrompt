using System.IO;
using System.Net.Http;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace VoicePrompt;

internal static class Rewrite
{
    static readonly string KeyFile = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "VoicePromptData", "key.dpapi");
    static readonly HttpClient Client = new(new HttpClientHandler { AllowAutoRedirect = false })
        { Timeout = TimeSpan.FromSeconds(45) };

    public static bool Saved => File.Exists(KeyFile);
    public static void Forget() => File.Delete(KeyFile);
    public static void Save(string key)
    {
        if (string.IsNullOrWhiteSpace(key) || key.Any(char.IsWhiteSpace))
            throw new ArgumentException();
        Directory.CreateDirectory(Path.GetDirectoryName(KeyFile)!);
        var bytes = Encoding.UTF8.GetBytes(key);
        try
        {
            File.WriteAllBytes(KeyFile + ".tmp", ProtectedData.Protect(bytes, null, DataProtectionScope.CurrentUser));
            File.Move(KeyFile + ".tmp", KeyFile, true);
        }
        finally { CryptographicOperations.ZeroMemory(bytes); }
    }

    public static async Task<string> RunAsync(string text, CancellationToken token)
    {
        using var req = new HttpRequestMessage(HttpMethod.Post, "https://api.deepseek.com/chat/completions");
        var bytes = ProtectedData.Unprotect(File.ReadAllBytes(KeyFile), null, DataProtectionScope.CurrentUser);
        try { req.Headers.Authorization = new("Bearer", Encoding.UTF8.GetString(bytes)); }
        finally { CryptographicOperations.ZeroMemory(bytes); }
        req.Content = JsonContent.Create(new
        {
            model = "deepseek-v4-pro",
            thinking = new { type = "disabled" },
            messages = new[] {
                new { role = "system", content = "Rewrite the spoken request as a concise AI prompt in the same language. Preserve names, code and constraints. Remove hesitation. Never add requirements, answer or execute the request. Return only the prompt." },
                new { role = "user", content = text }
            }
        });
        using var response = await Client.SendAsync(req, token);
        response.EnsureSuccessStatusCode();
        using var json = JsonDocument.Parse(await response.Content.ReadAsByteArrayAsync(token));
        var result = json.RootElement.GetProperty("choices")[0].GetProperty("message").GetProperty("content").GetString();
        return string.IsNullOrWhiteSpace(result) ? throw new InvalidDataException() : result.Trim();
    }
}
