# Publishing

这个目录已经按仓库根目录结构整理好了。

你换到那台有 GitHub SSH key 的电脑后，推荐这样做：

## Option 1

如果你还没有克隆目标仓库：

```powershell
git clone git@github.com:Sofier/snip-and-lookup.git
```

把本目录里的全部文件复制到仓库根目录，然后执行：

```powershell
git status
git add .
git commit -m "Add snip-and-lookup Windows OCR search tool"
git push origin main
```

## Option 2

如果目标仓库已经在另一台电脑上：

1. 直接把本目录里的全部文件覆盖复制到仓库根目录。
2. 在仓库目录执行：

```powershell
git status
git add .
git commit -m "Add snip-and-lookup Windows OCR search tool"
git push
```

## Included Files

- PowerShell 脚本
- `.cmd` 启动器
- `.gitignore`
- `README.md`

## Package

如果你不想手动挑文件，可以直接带走同目录下的 zip 包，再解压到仓库根目录。
