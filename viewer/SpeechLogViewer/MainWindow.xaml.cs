using System.IO;
using System.Windows;
using System.Windows.Input;
using Microsoft.Win32;

namespace SpeechLogViewer;

public partial class MainWindow : Window
{
    private readonly List<LogEntry> _entries = [];
    private string _loadedPath = string.Empty;
    private AppSortOrder _appSort = AppSortOrder.Alphabetical;

    private enum AppSortOrder
    {
        Alphabetical,
        ByCount,
    }

    public MainWindow()
    {
        InitializeComponent();
        Loaded += (_, _) => LoadTodaysLog();
    }

    private static string LogFolder() =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "JAWS Speech Log");

    private void LoadTodaysLog()
    {
        var today = Path.Combine(LogFolder(), DateTime.Now.ToString("yyyy-MM-dd") + ".txt");
        if (File.Exists(today))
        {
            LoadFile(today);
        }
        else
        {
            StatusText.Text = "No log for today. Press Ctrl+O to open one.";
        }
    }

    private void Open_Executed(object sender, ExecutedRoutedEventArgs e)
    {
        var dialog = new OpenFileDialog
        {
            InitialDirectory = LogFolder(),
            Filter = "Log files (*.txt)|*.txt|All files (*.*)|*.*",
        };
        if (dialog.ShowDialog(this) == true)
        {
            LoadFile(dialog.FileName);
        }
    }

    private void Reload_Executed(object sender, ExecutedRoutedEventArgs e)
    {
        if (_loadedPath.Length > 0)
        {
            LoadFile(_loadedPath);
        }
    }

    private void Exit_Click(object sender, RoutedEventArgs e) => Close();

    private void LoadFile(string path)
    {
        List<LogEntry> entries;
        try
        {
            entries = LogParser.Parse(File.ReadAllLines(path));
        }
        catch (IOException ex)
        {
            StatusText.Text = $"Could not read {Path.GetFileName(path)}: {ex.Message}";
            return;
        }

        _loadedPath = path;
        _entries.Clear();
        _entries.AddRange(entries);

        PopulateApps();
        ShowEntries();
        UpdateStatus();
        AppList.Focus();
    }

    private void PopulateApps(string selectedKey = "")
    {
        var choices = LogParser.GetApps(_entries)
            .Select(app => new AppChoice(app, app, CountFor(app)));
        choices = _appSort == AppSortOrder.Alphabetical
            ? choices.OrderBy(a => a.Name, StringComparer.OrdinalIgnoreCase)
            : choices.OrderByDescending(a => a.Count).ThenBy(a => a.Name, StringComparer.OrdinalIgnoreCase);

        AppList.Items.Clear();
        AppList.Items.Add(new AppChoice("All speech", string.Empty, _entries.Count));
        var index = 0;
        foreach (var choice in choices)
        {
            AppList.Items.Add(choice);
            if (choice.Key.Equals(selectedKey, StringComparison.OrdinalIgnoreCase))
            {
                index = AppList.Items.Count - 1;
            }
        }

        AppList.SelectedIndex = index;
    }

    private int CountFor(string app) =>
        _entries.Count(entry => entry.App.Equals(app, StringComparison.OrdinalIgnoreCase));

    private void SortAlpha_Click(object sender, RoutedEventArgs e) => SetAppSort(AppSortOrder.Alphabetical);

    private void SortCount_Click(object sender, RoutedEventArgs e) => SetAppSort(AppSortOrder.ByCount);

    private void SetAppSort(AppSortOrder sort)
    {
        _appSort = sort;
        SortAlphaMenuItem.IsChecked = sort == AppSortOrder.Alphabetical;
        SortCountMenuItem.IsChecked = sort == AppSortOrder.ByCount;
        PopulateApps(((AppChoice?)AppList.SelectedItem)?.Key ?? string.Empty);
    }

    private void AppList_SelectionChanged(object sender, System.Windows.Controls.SelectionChangedEventArgs e)
    {
        ShowEntries();
        UpdateStatus();
    }

    private void ShowEntries()
    {
        var choice = (AppChoice?)AppList.SelectedItem;
        var showApp = choice is null || choice.Key.Length == 0;

        SpeechList.Items.Clear();
        foreach (var entry in _entries)
        {
            if (!showApp && !entry.App.Equals(choice!.Key, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            SpeechList.Items.Add(FormatEntry(entry, showApp));
        }

        if (SpeechList.Items.Count > 0)
        {
            SpeechList.SelectedIndex = 0;
        }
    }

    private static string FormatEntry(LogEntry entry, bool showApp)
    {
        List<string> parts = [entry.Text];
        if (showApp && entry.App.Length > 0)
        {
            parts.Add(entry.App);
        }

        if (entry.Time.Length > 0)
        {
            parts.Add(entry.Time);
        }

        return string.Join(", ", parts);
    }

    private void AppList_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter)
        {
            e.Handled = true;
            if (SpeechList.Items.Count > 0)
            {
                if (SpeechList.SelectedIndex < 0)
                {
                    SpeechList.SelectedIndex = 0;
                }

                SpeechList.Focus();
            }
        }
    }

    private void SpeechList_SelectionChanged(object sender, System.Windows.Controls.SelectionChangedEventArgs e) =>
        UpdateStatus();

    private void UpdateStatus()
    {
        if (_loadedPath.Length == 0)
        {
            return;
        }

        var choice = (AppChoice?)AppList.SelectedItem;
        var shown = SpeechList.Items.Count;
        var position = SpeechList.SelectedIndex >= 0 ? $" Entry {SpeechList.SelectedIndex + 1} of {shown}." : string.Empty;

        if (choice is null || choice.Key.Length == 0)
        {
            StatusText.Text = $"{Path.GetFileName(_loadedPath)}: {shown} entries.{position}";
        }
        else
        {
            StatusText.Text = $"{Path.GetFileName(_loadedPath)}: {shown} of {_entries.Count} entries from {choice.Name}.{position}";
        }
    }

    // One row in the Apps list. The name comes first so type-ahead still matches it.
    private sealed record AppChoice(string Name, string Key, int Count)
    {
        public override string ToString() => $"{Name}, {Count} entries";
    }
}
