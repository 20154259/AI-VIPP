#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

# Configuration
$DesiredPythonFullVersion = '3.10.0'  # enforce exact patch version
$DesiredPythonMinor = '3.10'          # minor used with the 'py' launcher

# Move to the directory where this script is located
Set-Location -Path $PSScriptRoot

$projectRoot = $PSScriptRoot
$venvPath = Join-Path $projectRoot 'vipp_env'
$venvPython = Join-Path $venvPath 'Scripts/python.exe'
$activateScript = Join-Path $venvPath 'Scripts/Activate.ps1'
$ryvenExe = Join-Path $venvPath 'Scripts/ryven.exe'
$requirementsFile = Join-Path $projectRoot 'requirements.txt'

function Get-PythonVersion {
	param([string]$PythonExe)
	try {
		$v = & "$PythonExe" -c "import platform; print(platform.python_version())" 2>$null
		if ($LASTEXITCODE -eq 0 -and $v) { return $v.Trim() }
	} catch {}
	return $null
}

function Get-PyExecutableForMinor {
	param([string]$Minor) # e.g. '3.10'
	if (Get-Command py -ErrorAction SilentlyContinue) {
		try {
			$path = & py -$Minor -c "import sys; print(sys.executable)" 2>$null
			if ($LASTEXITCODE -eq 0 -and $path) { return $path.Trim() }
		} catch {}
	}
	return $null
}

function Ensure-DesiredPython {
	Write-Host "Checking for Python $DesiredPythonFullVersion..." -ForegroundColor Cyan
	$pyExe = Get-PyExecutableForMinor $DesiredPythonMinor
	if (-not $pyExe) {
		Write-Warning "Python $DesiredPythonMinor was not found via the Windows 'py' launcher."
		Write-Host "Please install Python $DesiredPythonFullVersion (64-bit) and ensure the 'py' launcher is installed." -ForegroundColor Yellow
		Write-Host "Download: https://www.python.org/downloads/release/python-3100/"
		exit 1
	}
	$ver = Get-PythonVersion $pyExe
	if ($ver -ne $DesiredPythonFullVersion) {
		Write-Warning "Found Python $ver for $DesiredPythonMinor, but Python $DesiredPythonFullVersion is required."
		Write-Host "Please install Python $DesiredPythonFullVersion and rerun this script." -ForegroundColor Yellow
		Write-Host "Download: https://www.python.org/downloads/release/python-3100/"
		exit 1
	}
	return $pyExe
}

function New-Venv {
	param(
		[string]$Path,
		[string]$PythonExe
	)
	Write-Host "Creating virtual environment at: $Path using $DesiredPythonFullVersion" -ForegroundColor Cyan
	& "$PythonExe" -m venv "$Path"
	if ($LASTEXITCODE -ne 0) {
		throw "Failed to create virtual environment at $Path with $PythonExe"
	}
}

function Try-ActivateVenv {
	if (Test-Path $activateScript) {
		try {
			. "$activateScript"
			Write-Host "Virtual environment activated." -ForegroundColor Green
		} catch {
			Write-Warning "Activation failed (execution policy?). Continuing without activation."
		}
	}
}

function Start-Ryven {
	if (Test-Path $ryvenExe) {
		& "$ryvenExe"
	} else {
		& "$venvPython" -m ryven
	}
}

# Ensure required Python is available
$desiredPythonExe = Ensure-DesiredPython

# Handle existing venv
$venvExists = Test-Path $venvPython
if ($venvExists) {
	$venvVer = Get-PythonVersion $venvPython
	if ($venvVer -ne $DesiredPythonFullVersion) {
		Write-Warning "Existing venv uses Python $venvVer. Recreating with Python $DesiredPythonFullVersion..."
		try {
			Remove-Item -Recurse -Force "$venvPath"
		} catch {
			throw "Failed to remove existing venv at $venvPath. Close any processes using it and try again."
		}
		$venvExists = $false
	}
}

if ($venvExists) {
	Write-Host "Existing virtual environment detected. Using it to start Ryven..." -ForegroundColor Cyan
	Try-ActivateVenv
	Start-Ryven
	exit 0
}

# No venv yet: create and install dependencies
New-Venv -Path $venvPath -PythonExe $desiredPythonExe

if (-not (Test-Path $venvPython)) {
	throw "Failed to create virtual environment at $venvPath"
}

Write-Host "Upgrading pip..." -ForegroundColor Cyan
& "$venvPython" -m pip install --upgrade pip

if (Test-Path $requirementsFile) {
	Write-Host "Installing dependencies from requirements.txt..." -ForegroundColor Cyan
	& "$venvPython" -m pip install -r "$requirementsFile"
} else {
	Write-Warning "requirements.txt not found; skipping dependency installation."
}

Write-Host "Installing local packages (editable)..." -ForegroundColor Cyan
& "$venvPython" -m pip install -e (Join-Path $projectRoot 'ryven-editor')
& "$venvPython" -m pip install -e (Join-Path $projectRoot 'ryvencore-qt')

Try-ActivateVenv

Write-Host "Starting Ryven..." -ForegroundColor Cyan
Start-Ryven
