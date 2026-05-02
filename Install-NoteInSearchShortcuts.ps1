[CmdletBinding()]
param(
    [ValidateSet("bing", "baidu", "google")]
    [string]$Engine = "bing",

    [string]$ExtraKeywords = "",

    [string]$CaptureHotkey = "Ctrl+Alt+Q",

    [string]$ClipboardHotkey = "Ctrl+Alt+W"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$desktopPath = [Environment]::GetFolderPath("Desktop")
$powershellPath = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
$captureScriptPath = Join-Path $PSScriptRoot "Invoke-ScreenOcrSearch.ps1"
$clipboardScriptPath = Join-Path $PSScriptRoot "Invoke-ClipboardOcrSearch.ps1"
$shell = New-Object -ComObject WScript.Shell

function New-NoteInShortcut {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ShortcutPath,

        [Parameter(Mandatory = $true)]
        [string]$ScriptPath,

        [Parameter(Mandatory = $true)]
        [string]$Hotkey
    )

    $shortcut = $shell.CreateShortcut($ShortcutPath)
    $shortcut.TargetPath = $powershellPath
    $shortcut.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -Engine {1}' -f $ScriptPath, $Engine

    if ($ExtraKeywords) {
        $escapedKeywords = $ExtraKeywords.Replace('"', '\"')
        $shortcut.Arguments += ' -ExtraKeywords "{0}"' -f $escapedKeywords
    }

    $shortcut.WorkingDirectory = $PSScriptRoot
    $shortcut.IconLocation = "$env:SystemRoot\System32\shell32.dll,22"
    $shortcut.WindowStyle = 7
    $shortcut.Hotkey = $Hotkey
    $shortcut.Description = "Capture a question, OCR it, and search it in the browser."
    $shortcut.Save()
}

New-NoteInShortcut -ShortcutPath (Join-Path $desktopPath "NoteIn Capture Search.lnk") -ScriptPath $captureScriptPath -Hotkey $CaptureHotkey
New-NoteInShortcut -ShortcutPath (Join-Path $desktopPath "NoteIn Clipboard Search.lnk") -ScriptPath $clipboardScriptPath -Hotkey $ClipboardHotkey

Write-Host "Created shortcuts on the desktop:"
Write-Host "  NoteIn Capture Search.lnk ($CaptureHotkey)"
Write-Host "  NoteIn Clipboard Search.lnk ($ClipboardHotkey)"

