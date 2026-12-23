using System.Text.RegularExpressions;

namespace SpeechLogViewer;

// One line of speech from the log, with the time and program it was said under.
public sealed record LogEntry(string Time, string App, string Text, bool IsMarker);

public static partial class LogParser
{
    // A section header: "=== 07:04 Code.exe". The program part can hold spaces,
    // because Store apps are logged under their window title.
    [GeneratedRegex(@"^=== (\d{1,2}:\d{2}) (.+)$")]
    private static partial Regex SectionHeader();

    // Parses raw log lines. Blank lines are skipped, since they would only be
    // silent stops when arrowing through the entries.
    public static List<LogEntry> Parse(IEnumerable<string> lines)
    {
        var entries = new List<LogEntry>();
        var time = string.Empty;
        var app = string.Empty;

        foreach (var rawLine in lines)
        {
            var line = rawLine.TrimEnd();
            if (string.IsNullOrWhiteSpace(line))
            {
                continue;
            }

            if (line.StartsWith("=== ", StringComparison.Ordinal))
            {
                var header = SectionHeader().Match(line);
                if (header.Success)
                {
                    time = header.Groups[1].Value;
                    app = header.Groups[2].Value.Trim();
                }
                else
                {
                    // A marker such as "=== Speech History was cleared". It keeps
                    // the current time and program so it still shows in a filtered view.
                    entries.Add(new LogEntry(time, app, line, IsMarker: true));
                }

                continue;
            }

            entries.Add(new LogEntry(time, app, line, IsMarker: false));
        }

        return entries;
    }

    // Each program in the log, in the order it first spoke. Markers and speech
    // before the first header carry no program and are left out.
    public static List<string> GetApps(IEnumerable<LogEntry> entries)
    {
        var apps = new List<string>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var entry in entries)
        {
            if (entry.App.Length > 0 && seen.Add(entry.App))
            {
                apps.Add(entry.App);
            }
        }

        return apps;
    }
}
