[CmdletBinding()]
param(
    [ValidateSet("bing", "baidu", "google")]
    [string]$Engine = "bing",

    [int]$MaxQueryChars = 180,

    [string]$ExtraKeywords = "",

    [string]$LanguageTag = "zh-Hans-CN"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. "$PSScriptRoot\NoteInSearch.Common.ps1"

$capture = $null
$tempImagePath = $null

try {
    $capture = Get-NoteInSearchCapture
    if ($null -eq $capture) {
        exit 0
    }

    $tempImagePath = Save-NoteInSearchBitmapToTempFile -Bitmap $capture
    $ocrText = Get-NoteInSearchOcrText -ImagePath $tempImagePath -LanguageTag $LanguageTag
    $query = Normalize-NoteInSearchText -Text $ocrText -MaxQueryChars $MaxQueryChars -ExtraKeywords $ExtraKeywords

    if (-not $query) {
        Show-NoteInSearchMessage -Text "No searchable text was recognized. Try capturing a smaller and clearer area." -Icon Warning
        exit 1
    }

    Set-NoteInSearchClipboardText -Text $query
    Start-NoteInWebSearch -Query $query -Engine $Engine
}
catch {
    Show-NoteInSearchMessage -Text $_.Exception.Message -Icon Error
    exit 1
}
finally {
    if ($null -ne $capture) {
        $capture.Dispose()
    }

    if ($tempImagePath -and (Test-Path -LiteralPath $tempImagePath)) {
        Remove-Item -LiteralPath $tempImagePath -Force
    }
}
