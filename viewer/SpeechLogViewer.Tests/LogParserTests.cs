using SpeechLogViewer;

namespace SpeechLogViewer.Tests;

public class LogParserTests
{
    [Fact]
    public void SpeechTakesTimeAndAppFromItsHeader()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Code.exe",
            "Visual Studio Code",
            "Release notes 0.1.0.md",
        ]);

        Assert.Equal(
        [
            new LogEntry("07:04", "Code.exe", "Visual Studio Code", IsMarker: false),
            new LogEntry("07:04", "Code.exe", "Release notes 0.1.0.md", IsMarker: false),
        ],
        entries);
    }

    [Fact]
    public void NewHeaderChangesTimeAndApp()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Code.exe",
            "first",
            "=== 07:05 Notepad.exe",
            "second",
        ]);

        Assert.Equal("07:05", entries[1].Time);
        Assert.Equal("Notepad.exe", entries[1].App);
        Assert.Equal("second", entries[1].Text);
    }

    [Fact]
    public void AppNameCanHoldSpaces()
    {
        // Store apps are logged under their window title.
        var entries = LogParser.Parse([
            "=== 12:00 Windows Terminal Preview",
            "hello",
        ]);

        Assert.Equal("Windows Terminal Preview", entries[0].App);
    }

    [Fact]
    public void MarkersBecomeEntriesUnderTheCurrentHeader()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Code.exe",
            "=== Speech History was cleared",
        ]);

        var marker = Assert.Single(entries);
        Assert.True(marker.IsMarker);
        Assert.Equal("07:04", marker.Time);
        Assert.Equal("Code.exe", marker.App);
        Assert.Equal("=== Speech History was cleared", marker.Text);
    }

    [Fact]
    public void BlankLinesAreSkipped()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Code.exe",
            "first",
            string.Empty,
            "   ",
            "second",
        ]);

        Assert.Equal(["first", "second"], entries.Select(e => e.Text));
    }

    [Fact]
    public void TrailingSpacesAreTrimmed()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Code.exe",
            "Items View   List box     ",
        ]);

        Assert.Equal("Items View   List box", Assert.Single(entries).Text);
    }

    [Fact]
    public void SpeechBeforeAnyHeaderHasNoTimeOrApp()
    {
        var entries = LogParser.Parse(["early line"]);

        Assert.Equal(new LogEntry(string.Empty, string.Empty, "early line", IsMarker: false), Assert.Single(entries));
    }

    [Fact]
    public void GetAppsListsEachProgramOnceInFirstSpokenOrder()
    {
        var entries = LogParser.Parse([
            "=== 07:04 Explorer.EXE",
            "a",
            "=== 07:04 Code.exe",
            "b",
            "=== 07:05 EXPLORER.exe",
            "c",
        ]);

        Assert.Equal(["Explorer.EXE", "Code.exe"], LogParser.GetApps(entries));
    }
}
