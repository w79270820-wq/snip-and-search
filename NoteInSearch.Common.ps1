Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Runtime.WindowsRuntime

$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.FileAccessMode, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Media.Ocr, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrResult, Windows.Media.Ocr, ContentType = WindowsRuntime]

if (-not ("NoteInSearch.NativeMethods" -as [type])) {
    Add-Type -ReferencedAssemblies @(
        [System.Windows.Forms.Form].Assembly.Location,
        [System.Drawing.Bitmap].Assembly.Location
    ) -TypeDefinition @"
using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace NoteInSearch
{
    public static class NativeMethods
    {
        [DllImport("user32.dll")]
        public static extern bool SetProcessDPIAware();
    }

    public class CaptureOverlayForm : Form
    {
        public CaptureOverlayForm()
        {
            this.DoubleBuffered = true;
            this.SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.ResizeRedraw,
                true
            );
            this.UpdateStyles();
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
        }
    }
}
"@
}

[NoteInSearch.NativeMethods]::SetProcessDPIAware() | Out-Null

$script:GetAwaiterMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
    Where-Object {
        $_.Name -eq "GetAwaiter" -and
        $_.IsGenericMethod -and
        $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.IsGenericType -and
        $_.GetParameters()[0].ParameterType.GetGenericTypeDefinition().FullName -eq 'Windows.Foundation.IAsyncOperation`1'
    } |
    Select-Object -First 1

if ($null -eq $script:GetAwaiterMethod) {
    throw "Unable to locate the WinRT GetAwaiter method."
}

function Invoke-WinRtTask {
    param(
        [Parameter(Mandatory = $true)]
        $AsyncTask,

        [Parameter(Mandatory = $true)]
        [Type]$ResultType
    )

    $awaiter = $script:GetAwaiterMethod.MakeGenericMethod($ResultType).Invoke($null, @($AsyncTask))
    return $awaiter.GetResult()
}

function Show-NoteInSearchMessage {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,

        [string]$Title = "NoteIn Search",

        [ValidateSet("Information", "Warning", "Error")]
        [string]$Icon = "Information"
    )

    $iconMap = @{
        Information = [System.Windows.Forms.MessageBoxIcon]::Information
        Warning     = [System.Windows.Forms.MessageBoxIcon]::Warning
        Error       = [System.Windows.Forms.MessageBoxIcon]::Error
    }

    [System.Windows.Forms.MessageBox]::Show(
        $Text,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::OK,
        $iconMap[$Icon]
    ) | Out-Null
}

function Get-NoteInSearchRectangle {
    param(
        [Parameter(Mandatory = $true)]
        [System.Drawing.Point]$Start,

        [Parameter(Mandatory = $true)]
        [System.Drawing.Point]$End
    )

    $left = [Math]::Min($Start.X, $End.X)
    $top = [Math]::Min($Start.Y, $End.Y)
    $width = [Math]::Abs($End.X - $Start.X)
    $height = [Math]::Abs($End.Y - $Start.Y)
    return New-Object System.Drawing.Rectangle($left, $top, $width, $height)
}

function Get-NoteInSearchCapture {
    $virtualScreen = [System.Windows.Forms.SystemInformation]::VirtualScreen

    $screenBitmap = New-Object System.Drawing.Bitmap($virtualScreen.Width, $virtualScreen.Height)
    $graphics = [System.Drawing.Graphics]::FromImage($screenBitmap)
    try {
        $graphics.CopyFromScreen(
            $virtualScreen.Left,
            $virtualScreen.Top,
            0,
            0,
            $virtualScreen.Size
        )
    }
    finally {
        $graphics.Dispose()
    }

    $dimmedBitmap = New-Object System.Drawing.Bitmap($screenBitmap.Width, $screenBitmap.Height)
    $dimmedGraphics = [System.Drawing.Graphics]::FromImage($dimmedBitmap)
    try {
        $dimmedGraphics.DrawImage($screenBitmap, 0, 0)
        $overlayBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(95, 0, 0, 0))
        try {
            $dimmedGraphics.FillRectangle($overlayBrush, 0, 0, $dimmedBitmap.Width, $dimmedBitmap.Height)
        }
        finally {
            $overlayBrush.Dispose()
        }
    }
    finally {
        $dimmedGraphics.Dispose()
    }

    $selectionForm = New-Object NoteInSearch.CaptureOverlayForm
    $selectionForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $selectionForm.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $selectionForm.Bounds = $virtualScreen
    $selectionForm.TopMost = $true
    $selectionForm.ShowInTaskbar = $false
    $selectionForm.KeyPreview = $true
    $selectionForm.Cursor = [System.Windows.Forms.Cursors]::Cross
    $selectionForm.BackColor = [System.Drawing.Color]::Black
    $selectionForm.Text = "NoteIn Search Capture"

    $selectionState = [pscustomobject]@{
        IsSelecting = $false
        StartPoint  = New-Object System.Drawing.Point(0, 0)
        EndPoint    = New-Object System.Drawing.Point(0, 0)
        Selection   = [System.Drawing.Rectangle]::Empty
        Captured    = $null
        Cancelled   = $true
    }

    $selectionForm.Add_Paint({
        param($sender, $eventArgs)

        $eventArgs.Graphics.DrawImageUnscaled($dimmedBitmap, 0, 0)

        $selectionFill = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, 30, 144, 255))
        $selectionPen = New-Object System.Drawing.Pen([System.Drawing.Color]::DodgerBlue, 2)
        $hintBrush = [System.Drawing.Brushes]::White

        try {
            if ($selectionState.Selection.Width -gt 0 -and $selectionState.Selection.Height -gt 0) {
                $eventArgs.Graphics.DrawImage(
                    $screenBitmap,
                    $selectionState.Selection,
                    $selectionState.Selection,
                    [System.Drawing.GraphicsUnit]::Pixel
                )
                $eventArgs.Graphics.FillRectangle($selectionFill, $selectionState.Selection)
                $eventArgs.Graphics.DrawRectangle($selectionPen, $selectionState.Selection)
            }

            $eventArgs.Graphics.DrawString(
                "Drag to capture. Esc or right click to cancel.",
                $sender.Font,
                $hintBrush,
                18,
                18
            )
        }
        finally {
            $selectionFill.Dispose()
            $selectionPen.Dispose()
        }
    })

    $selectionForm.Add_MouseDown({
        param($sender, $eventArgs)

        if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
            $selectionState.Cancelled = $true
            $sender.Close()
            return
        }

        if ($eventArgs.Button -ne [System.Windows.Forms.MouseButtons]::Left) {
            return
        }

        $selectionState.IsSelecting = $true
        $selectionState.Cancelled = $false
        $selectionState.StartPoint = $eventArgs.Location
        $selectionState.EndPoint = $eventArgs.Location
        $selectionState.Selection = [System.Drawing.Rectangle]::Empty
        $sender.Invalidate()
    })

    $selectionForm.Add_MouseMove({
        param($sender, $eventArgs)

        if (-not $selectionState.IsSelecting) {
            return
        }

        $selectionState.EndPoint = $eventArgs.Location
        $selectionState.Selection = Get-NoteInSearchRectangle -Start $selectionState.StartPoint -End $selectionState.EndPoint
        $sender.Invalidate()
    })

    $selectionForm.Add_MouseUp({
        param($sender, $eventArgs)

        if ($eventArgs.Button -ne [System.Windows.Forms.MouseButtons]::Left -or -not $selectionState.IsSelecting) {
            return
        }

        $selectionState.IsSelecting = $false
        $selectionState.EndPoint = $eventArgs.Location
        $selectionState.Selection = Get-NoteInSearchRectangle -Start $selectionState.StartPoint -End $selectionState.EndPoint

        if ($selectionState.Selection.Width -lt 12 -or $selectionState.Selection.Height -lt 12) {
            $selectionState.Cancelled = $true
            $sender.Close()
            return
        }

        $selectionState.Captured = $screenBitmap.Clone($selectionState.Selection, $screenBitmap.PixelFormat)
        $selectionState.Cancelled = $false
        $sender.Close()
    })

    $selectionForm.Add_KeyDown({
        param($sender, $eventArgs)

        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
            $selectionState.Cancelled = $true
            $sender.Close()
        }
    })

    try {
        $selectionForm.ShowDialog() | Out-Null
    }
    finally {
        $selectionForm.Dispose()
        $dimmedBitmap.Dispose()
        $screenBitmap.Dispose()
    }

    if ($selectionState.Cancelled -or $null -eq $selectionState.Captured) {
        return $null
    }

    return $selectionState.Captured
}

function Save-NoteInSearchBitmapToTempFile {
    param(
        [Parameter(Mandatory = $true)]
        [System.Drawing.Bitmap]$Bitmap
    )

    $tempFile = Join-Path $env:TEMP ("notein-search-" + [Guid]::NewGuid().ToString("N") + ".png")
    $Bitmap.Save($tempFile, [System.Drawing.Imaging.ImageFormat]::Png)
    return $tempFile
}

function Get-NoteInSearchOcrEngine {
    param(
        [string]$LanguageTag
    )

    if ($LanguageTag) {
        $requestedLanguage = [Windows.Globalization.Language]::new($LanguageTag)
        foreach ($availableLanguage in [Windows.Media.Ocr.OcrEngine]::AvailableRecognizerLanguages) {
            if ($availableLanguage.LanguageTag -eq $requestedLanguage.LanguageTag) {
                $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($requestedLanguage)
                if ($null -ne $engine) {
                    return $engine
                }
            }
        }
    }

    $fallback = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    if ($null -eq $fallback) {
        throw "Windows OCR is not available. Install a language pack that supports OCR first."
    }

    return $fallback
}

function Get-NoteInSearchOcrText {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ImagePath,

        [string]$LanguageTag
    )

    $resolvedPath = (Resolve-Path -LiteralPath $ImagePath).Path
    $ocrEngine = Get-NoteInSearchOcrEngine -LanguageTag $LanguageTag
    $storageFile = Invoke-WinRtTask -AsyncTask ([Windows.Storage.StorageFile]::GetFileFromPathAsync($resolvedPath)) -ResultType ([Windows.Storage.StorageFile])
    $fileStream = Invoke-WinRtTask -AsyncTask ($storageFile.OpenAsync([Windows.Storage.FileAccessMode]::Read)) -ResultType ([Windows.Storage.Streams.IRandomAccessStream])

    try {
        $bitmapDecoder = Invoke-WinRtTask -AsyncTask ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($fileStream)) -ResultType ([Windows.Graphics.Imaging.BitmapDecoder])
        $softwareBitmap = Invoke-WinRtTask -AsyncTask ($bitmapDecoder.GetSoftwareBitmapAsync()) -ResultType ([Windows.Graphics.Imaging.SoftwareBitmap])
        $ocrResult = Invoke-WinRtTask -AsyncTask ($ocrEngine.RecognizeAsync($softwareBitmap)) -ResultType ([Windows.Media.Ocr.OcrResult])
        return $ocrResult.Text
    }
    finally {
        if ($null -ne $fileStream) {
            $fileStream.Dispose()
        }
    }
}

function Normalize-NoteInSearchText {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,

        [int]$MaxQueryChars = 180,

        [string]$ExtraKeywords
    )

    $normalized = $Text
    $normalized = $normalized -replace "\r\n?", "`n"
    $normalized = $normalized -replace "[\t ]+", " "
    $normalized = $normalized -replace "\s*`n\s*", " "
    $normalized = $normalized.Trim()

    if (-not $normalized) {
        return ""
    }

    $optionPattern = '(?=\s*[A-D\uFF21-\uFF24][.\u3001])'
    $optionMatch = [regex]::Match($normalized, $optionPattern)
    if ($optionMatch.Success -and $optionMatch.Index -gt 15) {
        $normalized = $normalized.Substring(0, $optionMatch.Index).Trim()
    }

    if ($normalized.Length -gt $MaxQueryChars) {
        $normalized = $normalized.Substring(0, $MaxQueryChars).Trim()
    }

    if ($ExtraKeywords) {
        $normalized = ($normalized + " " + $ExtraKeywords.Trim()).Trim()
    }

    return $normalized
}

function Set-NoteInSearchClipboardText {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )

    [System.Windows.Forms.Clipboard]::SetText($Text)
}

function Start-NoteInWebSearch {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Query,

        [ValidateSet("bing", "baidu", "google")]
        [string]$Engine = "bing"
    )

    $baseUrls = @{
        bing   = "https://www.bing.com/search?q="
        baidu  = "https://www.baidu.com/s?wd="
        google = "https://www.google.com/search?q="
    }

    $encodedQuery = [Uri]::EscapeDataString($Query)
    Start-Process ($baseUrls[$Engine] + $encodedQuery)
}
