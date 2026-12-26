# Upload a selected CSV file to GitHub as finance/Portfolios.csv
# Author: GitHub Copilot
# Usage: .\upload-portfolio.ps1

param(
    [string]$LocalFilePath = $null,
    [switch]$DeleteAfterUpload
)

# Function to select a file using Windows file dialog
function Select-File {
    param(
        [string]$InitialDirectory = [Environment]::GetFolderPath('UserProfile') + '\Downloads',
        [string]$Filter = "CSV files (*.csv)|*.csv|All files (*.*)|*.*"
    )
    
    Add-Type -AssemblyName System.Windows.Forms
    
    $fileDialog = New-Object System.Windows.Forms.OpenFileDialog
    $fileDialog.InitialDirectory = $InitialDirectory
    $fileDialog.Filter = $Filter
    $fileDialog.Title = "Select CSV file to upload as Portfolios.csv"
    $fileDialog.Multiselect = $false
    
    $result = $fileDialog.ShowDialog()
    
    if ($result -eq 'OK') {
        return $fileDialog.FileName
    }
    
    return $null
}

# Function to upload a file to the finance folder in the GitHub repository
function Upload-FileToGitHub {
    param(
        [string]$LocalFile,
        [string]$Token,
        [string]$RepositoryRoot
    )
    
    try {
        $remoteUrl = & git -C $RepositoryRoot remote get-url origin 2>$null
        if ($LASTEXITCODE -ne 0 -or $remoteUrl -notmatch '^(?:https?://github\.com/|git@github\.com:|ssh://git@github\.com/)([^/]+)/([^/]+?)(?:\.git)?/?$') {
            throw "Could not determine the GitHub owner and repository from this folder's origin remote."
        }

        $owner = $Matches[1]
        $repository = $Matches[2]
        $headers = @{
            Accept = "application/vnd.github+json"
            Authorization = "Bearer $Token"
            "X-GitHub-Api-Version" = "2022-11-28"
            "User-Agent" = "GreggDictionary-PortfolioUploader"
        }
        $repositoryUri = "https://api.github.com/repos/$owner/$repository"
        $repositoryInfo = Invoke-RestMethod -Uri $repositoryUri -Headers $headers -Method Get
        $branch = $repositoryInfo.default_branch
        if ([string]::IsNullOrWhiteSpace($branch)) {
            throw "GitHub did not report a default branch for $owner/$repository."
        }

        $fileUri = "$repositoryUri/contents/finance/Portfolios.csv"
        $sha = $null
        try {
            $existingFile = Invoke-RestMethod -Uri "$fileUri`?ref=$([uri]::EscapeDataString($branch))" -Headers $headers -Method Get
            $sha = $existingFile.sha
        }
        catch {
            $statusCode = 0
            if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
                $statusCode = [int]$_.Exception.Response.StatusCode
            }
            if ($statusCode -ne 404) {
                throw
            }
        }

        $payload = @{
            message = "Update portfolio CSV"
            content = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($LocalFile))
            branch = $branch
        }
        if ($sha) {
            $payload.sha = $sha
        }

        Write-Host "Uploading: $(Split-Path $LocalFile -Leaf) as finance/Portfolios.csv" -ForegroundColor Cyan
        Write-Host "GitHub repository: $owner/$repository ($branch)" -ForegroundColor Cyan
        $result = Invoke-RestMethod -Uri $fileUri -Headers $headers -Method Put `
            -ContentType "application/json" -Body ($payload | ConvertTo-Json -Depth 3 -Compress)
        Write-Host "Upload successful! Commit: $($result.commit.sha)" -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "Error uploading file to GitHub: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Prompt-DeleteSourceFile {
    param(
        [switch]$DeleteAfterUpload
    )

    if ($DeleteAfterUpload) {
        Write-Host "Auto-deleting source file as requested..." -ForegroundColor Yellow
        return $true
    }

    try {
        Write-Host "`nDelete the source file? [Y/N] (default: Y): " -ForegroundColor Yellow -NoNewline
        $response = Read-Host
        if ([string]::IsNullOrWhiteSpace($response)) {
            return $true
        }

        $normalized = $response.Trim().ToLowerInvariant()
        return ($normalized -notin @('n','no'))
    }
    catch {
        Write-Host "Unable to read your choice. Keeping the source file." -ForegroundColor Cyan
        return $false
    }
}

# Main script execution
Write-Host "=== Portfolio CSV Uploader ===" -ForegroundColor Magenta
Write-Host "Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Gray

if ([string]::IsNullOrWhiteSpace($env:GH_TOKEN)) {
    $env:GH_TOKEN = $env:GITHUB_TOKEN
}
if ([string]::IsNullOrWhiteSpace($env:GH_TOKEN)) {
    Write-Host "Set the GH_TOKEN environment variable to a GitHub token with Contents read/write access, then run this script again." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

# Determine file path
if ($LocalFilePath) {
    $filePath = $LocalFilePath
    Write-Host "Using specified file: $filePath" -ForegroundColor Cyan
} else {
    # Show file selection dialog
    Write-Host "Select the CSV file to upload..." -ForegroundColor Yellow
    $filePath = Select-File
    
    if (-not $filePath) {
        Write-Host "File selection cancelled." -ForegroundColor Yellow
        Write-Host "`nPress any key to exit..." -ForegroundColor Gray
        $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
        exit 0
    }
    
    Write-Host "Selected file: $filePath" -ForegroundColor Green
}

# Check if local file exists
if (-not (Test-Path $filePath)) {
    Write-Host "Selected file not found: $filePath" -ForegroundColor Red
    Write-Host "`nPress any key to exit..." -ForegroundColor Gray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

# Get file info
$fileInfo = Get-Item $filePath
Write-Host "File: $($fileInfo.Name)" -ForegroundColor White
Write-Host "Size: $([math]::Round($fileInfo.Length / 1KB, 2)) KB" -ForegroundColor White
Write-Host "Modified: $($fileInfo.LastWriteTime)" -ForegroundColor White

# Upload the file
Write-Host "`nStarting upload..." -ForegroundColor Yellow
$scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
$repositoryRoot = & git -C $scriptDirectory rev-parse --show-toplevel 2>$null
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($repositoryRoot)) {
    Write-Host "Could not locate the Git repository containing this script." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}
$success = Upload-FileToGitHub -LocalFile $filePath -Token $env:GH_TOKEN -RepositoryRoot $repositoryRoot

if ($success) {
    Write-Host "`n✅ Upload completed successfully!" -ForegroundColor Green
    Write-Host "Your file is now available as finance/Portfolios.csv on GitHub." -ForegroundColor Green
    
    # Create local copy as Portfolios.csv in the finance directory
    try {
        $scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
        $localCopyPath = Join-Path $scriptDirectory "Portfolios.csv"
        
        # Only copy if it's not already the target file
        if ($filePath -ne $localCopyPath) {
            Copy-Item $filePath $localCopyPath -Force
            Write-Host "✅ Local copy saved as: $localCopyPath" -ForegroundColor Green
            Write-Host "The repository now has a local copy of the uploaded file." -ForegroundColor Cyan
        } else {
            Write-Host "✅ File is already Portfolios.csv in the correct location." -ForegroundColor Green
        }
    }
    catch {
        Write-Host "⚠️ Warning: Failed to create local copy: $($_.Exception.Message)" -ForegroundColor Yellow
        Write-Host "Upload was successful, but local copy creation failed." -ForegroundColor Yellow
    }
} else {
    Write-Host "`n❌ Upload failed!" -ForegroundColor Red
}

# Only offer to delete the source after GitHub confirms the upload.
if ($success) {
    $shouldDelete = Prompt-DeleteSourceFile -DeleteAfterUpload:$DeleteAfterUpload

    if ($shouldDelete) {
        try {
            Remove-Item $filePath -Force
            Write-Host "✅ Source file deleted successfully!" -ForegroundColor Green
        }
        catch {
            Write-Host "❌ Failed to delete source file: $($_.Exception.Message)" -ForegroundColor Red
        }
    } else {
        Write-Host "Source file kept as requested." -ForegroundColor Cyan
    }
} else {
    Write-Host "Source file kept because the upload did not succeed." -ForegroundColor Cyan
    Read-Host "Press Enter to exit"
    exit 1
}