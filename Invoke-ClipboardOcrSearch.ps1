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

$clipboardBitmap = $null
$tempImagePath = $null

try {
    if (-not [System.Windows.Forms.Clipboard]::ContainsImage()) {
        Show-NoteInSearchMessage -Text "There is no image in the clipboard. Take a screenshot first, then run this script." -Icon Warning
        exit 1
    }

    $clipboardImage = [System.Windows.Forms.Clipboard]::GetImage()
    $clipboardBitmap = New-Object System.Drawing.Bitmap($clipboardImage)
    $tempImagePath = Save-NoteInSearchBitmapToTempFile -Bitmap $clipboardBitmap

    $ocrText = Get-NoteInSearchOcrText -ImagePath $tempImagePath -LanguageTag $LanguageTag
    $query = Normalize-NoteInSearchText -Text $ocrText -MaxQueryChars $MaxQueryChars -ExtraKeywords $ExtraKeywords

    if (-not $query) {
        Show-NoteInSearchMessage -Text "No searchable text was recognized from the clipboard image." -Icon Warning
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
    if ($null -ne $clipboardBitmap) {
        $clipboardBitmap.Dispose()
    }

    if ($tempImagePath -and (Test-Path -LiteralPath $tempImagePath)) {
        Remove-Item -LiteralPath $tempImagePath -Force
    }
}
