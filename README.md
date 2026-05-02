# snip-and-lookup

一个面向 Windows 的本地小工具，目标是把：

`截图 -> OCR -> 打开搜索引擎`

压缩成尽量少的动作，适合在 `NoteIn`、PDF 阅读器、网页题库等界面里快速检索题干信息。

## Features

- 全屏框选截图后，自动 OCR 并打开浏览器搜索
- 直接读取剪贴板中的截图，OCR 后搜索
- 自动把识别后的查询词复制到剪贴板
- 支持 `Bing`、`Baidu`、`Google`
- 不依赖 Python、Node.js 或第三方 OCR 引擎

## Requirements

- Windows 10 / 11
- Windows PowerShell 5.1
- 系统已安装可用的 OCR 语言包

建议至少安装简体中文 OCR 语言包：

- `zh-Hans-CN`

## Files

- `NoteInSearch.Common.ps1`
  公共函数，负责截图、OCR、文本清洗和搜索。
- `Invoke-ScreenOcrSearch.ps1`
  框选屏幕后直接搜索。
- `Invoke-ClipboardOcrSearch.ps1`
  从剪贴板读取图片并搜索。
- `Install-NoteInSearchShortcuts.ps1`
  在桌面创建两个带热键的快捷方式。
- `run_capture_search.cmd`
  双击执行“框选后搜索”。
- `run_clipboard_search.cmd`
  双击执行“剪贴板图片搜索”。

## Quick Start

在仓库根目录运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-NoteInSearchShortcuts.ps1
```

默认会在桌面创建两个快捷方式：

- `Ctrl + Alt + Q`
  直接框选屏幕区域，然后自动搜索。
- `Ctrl + Alt + W`
  先用任意截图工具把图片放进剪贴板，再自动搜索。

## Common Commands

使用百度搜索：

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-NoteInSearchShortcuts.ps1 -Engine baidu
```

自动给搜索词附加关键词，例如 `行测`：

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-NoteInSearchShortcuts.ps1 -ExtraKeywords 行测
```

自定义热键：

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-NoteInSearchShortcuts.ps1 -CaptureHotkey "Ctrl+Alt+Q" -ClipboardHotkey "Ctrl+Alt+W"
```

## Usage Notes

- 搜索时尽量只框题干或你不懂的那一段，OCR 准确率会更高。
- 如果题目带有 `A/B/C/D` 选项，脚本会优先截取题干前半段作为搜索词。
- 如果你更依赖系统截图工具，也可以只使用 `Ctrl + Alt + W` 这条链路。

## Troubleshooting

### 按热键没有反应

- 先双击桌面的 `NoteIn Capture Search.lnk`
- 如果还是不行，重新运行 `Install-NoteInSearchShortcuts.ps1`

### OCR 结果很差

- 只框选题干，不要把整页都截进去
- 尽量避开浅色底纹、水印和复杂表格
- 检查系统是否安装了对应语言的 OCR 语言包

## Notes

- OCR 使用 Windows 自带的 `Windows.Media.Ocr`
- 脚本依赖 `System.Windows.Forms` 和 `System.Drawing`
- 当前仓库默认没有附带许可证文件；如果要公开发布，建议补一个 `LICENSE`
