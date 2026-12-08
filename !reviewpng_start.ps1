param(
    [string]$Folder = "D:\HostGatorFiles\public_html\notes\djsWords",
    [int]$Port = 8081
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "Review PNG Server - Select Folder"
$form.Size = New-Object System.Drawing.Size(600, 200)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.MaximizeBox = $false
$form.MinimizeBox = $false

$labelDescription = New-Object System.Windows.Forms.Label
$labelDescription.Text = "Current Folder:"
$labelDescription.Location = New-Object System.Drawing.Point(10, 10)
$labelDescription.AutoSize = $true
$form.Controls.Add($labelDescription)

$textBoxFolder = New-Object System.Windows.Forms.TextBox
$textBoxFolder.Text = $Folder
$textBoxFolder.Location = New-Object System.Drawing.Point(10, 35)
$textBoxFolder.Size = New-Object System.Drawing.Size(500, 20)
$form.Controls.Add($textBoxFolder)

$buttonBrowse = New-Object System.Windows.Forms.Button
$buttonBrowse.Text = "Browse..."
$buttonBrowse.Location = New-Object System.Drawing.Point(515, 35)
$buttonBrowse.Size = New-Object System.Drawing.Size(70, 20)
$form.Controls.Add($buttonBrowse)

$buttonBrowse.Add_Click({
    $folderBrowser = New-Object System.Windows.Forms.FolderBrowserDialog
    $folderBrowser.SelectedPath = $textBoxFolder.Text
    $folderBrowser.Description = "Select the folder to review"
    if ($folderBrowser.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $textBoxFolder.Text = $folderBrowser.SelectedPath
    }
})

$labelStatus = New-Object System.Windows.Forms.Label
$labelStatus.Text = "Path exists: Yes"
$labelStatus.Location = New-Object System.Drawing.Point(10, 65)
$labelStatus.ForeColor = [System.Drawing.Color]::Green
$labelStatus.AutoSize = $true
$form.Controls.Add($labelStatus)

$textBoxFolder.Add_TextChanged({
    if (Test-Path -LiteralPath $textBoxFolder.Text -PathType Container) {
        $labelStatus.Text = "Path exists: Yes"
        $labelStatus.ForeColor = [System.Drawing.Color]::Green
    } else {
        $labelStatus.Text = "Path exists: No"
        $labelStatus.ForeColor = [System.Drawing.Color]::Red
    }
})

$buttonOK = New-Object System.Windows.Forms.Button
$buttonOK.Text = "Launch Server"
$buttonOK.Location = New-Object System.Drawing.Point(400, 100)
$buttonOK.Size = New-Object System.Drawing.Size(90, 30)
$buttonOK.DialogResult = [System.Windows.Forms.DialogResult]::OK
$form.Controls.Add($buttonOK)

$buttonCancel = New-Object System.Windows.Forms.Button
$buttonCancel.Text = "Cancel"
$buttonCancel.Location = New-Object System.Drawing.Point(495, 100)
$buttonCancel.Size = New-Object System.Drawing.Size(90, 30)
$buttonCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
$form.Controls.Add($buttonCancel)

$form.AcceptButton = $buttonOK
$form.CancelButton = $buttonCancel

$result = $form.ShowDialog()

if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
    $Folder = $textBoxFolder.Text
} else {
    exit 0
}

$form.Dispose()

$toolFolder = Split-Path -Parent $PSCommandPath
$serverScript = Join-Path $toolFolder "!reviewpngs_server.py"
$encodedFolder = [System.Uri]::EscapeDataString($Folder)
$cacheBuster = [int](New-TimeSpan -Start (Get-Date -Year 1970 -Month 1 -Day 1) -End (Get-Date)).TotalSeconds
$reviewPage = "http://localhost:$Port/!reviewpngs.html?folder=$encodedFolder&v=$cacheBuster"

if (-not (Test-Path -LiteralPath $Folder -PathType Container)) {
    throw "Review folder does not exist: $Folder"
}

if (-not (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)) {
    $pythonLauncher = (Get-Command py -ErrorAction Stop).Source
    $serverCommand = "& '$pythonLauncher' -u '$serverScript' --folder '$Folder' --port $Port --open-browser"
    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoExit", "-Command", $serverCommand) -WorkingDirectory $toolFolder
} else {
    Start-Process $reviewPage
}