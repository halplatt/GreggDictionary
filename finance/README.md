# Portfolio CSV Upload

`UploadPortfolio.bat` launches `upload-portfolio.ps1` from this folder. The script asks you to select a CSV file and uploads it as `finance/Portfolios.csv` to the GitHub repository configured as this folder's `origin` remote. It targets the repository's default branch.

## Setup

Create a GitHub token with **Contents: read and write** permission for the repository. Set it in the environment as `GH_TOKEN` or `GITHUB_TOKEN` before launching the batch file. The script reads the token from the environment and does not save it in the repository or a config file.

In Windows, add `GH_TOKEN` as a user environment variable (search Start for **Edit environment variables for your account**), then open a new terminal before launching the batch file. Do not put the token in this repository or in a checked-in config file.

The script requires Git to be installed and the folder to be inside a GitHub clone with an `origin` remote. The token must be authorized to update the default branch; branch protection rules may require a pull request instead.

## Usage

1. Generate or locate the CSV file.
2. Run `UploadPortfolio.bat`.
3. Select the CSV file in the file dialog.
4. The script uploads it as `finance/Portfolios.csv` and saves a local copy in this folder.
5. After a successful upload, choose whether to delete the selected source file. If the upload fails, the source file is kept.
