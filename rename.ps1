param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidatePattern('^[A-Z][A-Za-z0-9]*$')]
    [string]$ProjectName,

    [Parameter(Position = 1)]
    [ValidatePattern('^$|^[A-Z][A-Za-z0-9]*$')]
    [string]$CompanyName = ""
)

$ErrorActionPreference = "Stop"
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$oldCompanyName = "AbpCompanyName"
$oldProjectName = "AbpZero"

$newRoot = if ([string]::IsNullOrWhiteSpace($CompanyName)) {
    $ProjectName
} else {
    "$CompanyName.$ProjectName"
}

$sourceRoot = (Get-Location).Path
$targetRoot = Join-Path $sourceRoot $newRoot

$excludedNames = @(
    ".git",
    ".vs",
    ".idea",
    "bin",
    "obj",
    "node_modules",
    ".DS_Store"
)

$textFileExtensions = @(
    ".asax",
    ".config",
    ".cs",
    ".cshtml",
    ".csproj",
    ".DotSettings",
    ".json",
    ".md",
    ".props",
    ".ps1",
    ".sh",
    ".sln",
    ".targets",
    ".ts",
    ".xaml",
    ".xml",
    ".yml",
    ".yaml"
)

$textFileNames = @(
    ".dockerignore",
    ".editorconfig",
    ".gitattributes",
    ".gitignore",
    ".prettierrc",
    "Dockerfile",
    "LICENSE",
    "NuGet.Config"
)

function Assert-TemplateInput {
    if (Test-Path -LiteralPath $targetRoot) {
        throw "Target folder already exists: $targetRoot"
    }

    $requiredItems = @(
        "src",
        "test",
        "AbpZero.sln"
    )

    foreach ($item in $requiredItems) {
        $path = Join-Path $sourceRoot $item
        if (-not (Test-Path -LiteralPath $path)) {
            throw "Required template item is missing: $item"
        }
    }
}

function Copy-TemplateDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RelativePath
    )

    $sourcePath = Join-Path $sourceRoot $RelativePath
    if (-not (Test-Path -LiteralPath $sourcePath)) {
        return
    }

    $destinationPath = Join-Path $targetRoot $RelativePath
    New-Item -ItemType Directory -Path $destinationPath -Force | Out-Null
    $sourceFullPath = (Get-Item -LiteralPath $sourcePath).FullName.TrimEnd([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)

    Get-ChildItem -LiteralPath $sourcePath -Force -Recurse |
        Where-Object { -not (Test-IsExcludedPath -Path $_.FullName -RootPath $sourceFullPath) } |
        ForEach-Object {
            $relativeChildPath = $_.FullName.Substring($sourceFullPath.Length).TrimStart([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)
            $childDestination = Join-Path $destinationPath $relativeChildPath

            if ($_.PSIsContainer) {
                New-Item -ItemType Directory -Path $childDestination -Force | Out-Null
            } else {
                $childDestinationDirectory = Split-Path -Parent $childDestination
                New-Item -ItemType Directory -Path $childDestinationDirectory -Force | Out-Null
                Copy-Item -LiteralPath $_.FullName -Destination $childDestination -Force
            }
        }
}

function Copy-TemplateFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RelativePath
    )

    $sourcePath = Join-Path $sourceRoot $RelativePath
    if (-not (Test-Path -LiteralPath $sourcePath)) {
        return
    }

    Copy-Item -LiteralPath $sourcePath -Destination $targetRoot -Force
}

function Test-IsExcludedPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $relativePath = $Path.Substring($RootPath.Length).TrimStart([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)
    $segments = $relativePath -split '[\\/]'

    foreach ($segment in $segments) {
        if ($excludedNames -contains $segment) {
            return $true
        }
    }

    return $false
}

function Test-IsTextTemplateFile {
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileInfo]$File
    )

    if ($textFileNames -contains $File.Name) {
        return $true
    }

    return $textFileExtensions -contains $File.Extension
}

function Rename-TemplateProject {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
    Write-Host "[$RootPath] Start rename directories..."

    Get-ChildItem -LiteralPath $RootPath -Force -Recurse -Directory |
        Where-Object {
            $_.Name.Contains($oldCompanyName) -or $_.Name.Contains($oldProjectName)
        } |
        Sort-Object { $_.FullName.Length } -Descending |
        ForEach-Object {
            $newDirectoryName = $_.Name.Replace($oldCompanyName, $CompanyName).Replace($oldProjectName, $ProjectName)
            Rename-Item -LiteralPath $_.FullName -NewName $newDirectoryName
            Write-Host "directory $($_.FullName)"
        }

    Write-Host "[$RootPath] Start replace file content and rename files..."

    Get-ChildItem -LiteralPath $RootPath -Force -Recurse -File |
        Where-Object { $excludedNames -notcontains $_.Name -and (Test-IsTextTemplateFile -File $_) } |
        ForEach-Object {
            $fileText = [System.IO.File]::ReadAllText($_.FullName, [System.Text.Encoding]::UTF8)
            $newFileText = $fileText.Replace($oldCompanyName, $CompanyName).Replace($oldProjectName, $ProjectName)

            if ($newFileText -ne $fileText) {
                [System.IO.File]::WriteAllText($_.FullName, $newFileText, [System.Text.UTF8Encoding]::new($false))
                Write-Host "file(change text) $($_.FullName)"
            }
        }

    Get-ChildItem -LiteralPath $RootPath -Force -Recurse -File |
        Where-Object { $excludedNames -notcontains $_.Name } |
        Sort-Object { $_.FullName.Length } -Descending |
        ForEach-Object {
            if ($_.Name.Contains($oldCompanyName) -or $_.Name.Contains($oldProjectName)) {
                $newFileName = $_.Name.Replace($oldCompanyName, $CompanyName).Replace($oldProjectName, $ProjectName)
                Rename-Item -LiteralPath $_.FullName -NewName $newFileName
                Write-Host "file(change name) $($_.FullName)"
            }
        }

    $remainingPlaceholders = Get-ChildItem -LiteralPath $RootPath -Force -Recurse -File |
        Where-Object { $excludedNames -notcontains $_.Name -and (Test-IsTextTemplateFile -File $_) } |
        Select-String -Pattern $oldCompanyName, $oldProjectName -SimpleMatch

    if ($remainingPlaceholders) {
        $remainingSummary = $remainingPlaceholders |
            Select-Object -First 20 |
            ForEach-Object { "$($_.Path):$($_.LineNumber)" }

        throw "Template placeholders remain after rename:`n$($remainingSummary -join [Environment]::NewLine)"
    }

    $elapsed.Stop()
    Write-Host "[$RootPath] Total Time Cost: $($elapsed.Elapsed)"
}

Assert-TemplateInput

Write-Host "Start copy template..."
Write-Host "The New Project: $newRoot"

New-Item -ItemType Directory -Path $targetRoot | Out-Null

@("src", "test", "etc", "manifests") | ForEach-Object {
    Copy-TemplateDirectory -RelativePath $_
}

@(
    ".dockerignore",
    ".gitattributes",
    ".gitignore",
    ".gitlab-ci.yml",
    ".prettierrc",
    "AbpZero.sln",
    "AbpZero.sln.DotSettings",
    "Dockerfile",
    "LICENSE",
    "NuGet.Config",
    "README.md",
    "add-migration.ps1",
    "add-migration.sh",
    "azure-pipelines.yml",
    "remove-migration.ps1"
) | ForEach-Object {
    Copy-TemplateFile -RelativePath $_
}

Rename-TemplateProject -RootPath $targetRoot
