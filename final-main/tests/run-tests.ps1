param(
  [string]$ProcessingRoot = "C:\Program Files\Processing",
  [string]$LibraryRoot = "$env:USERPROFILE\Documents\Processing\libraries"
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$testBuild = Join-Path ([IO.Path]::GetTempPath()) ('garden-test-' + [guid]::NewGuid().ToString('N'))
$javaBin = Join-Path $ProcessingRoot 'app\resources\jdk\bin'
$appCp = Join-Path $ProcessingRoot 'app\*'
$resources = Join-Path $ProcessingRoot 'app\resources'
& "$javaBin\java.exe" "-Dcompose.application.resources.dir=$resources" -cp $appCp processing.mode.java.Commander "--sketch=$repoRoot\gardenOfStillness" "--output=$testBuild" --build
if ($LASTEXITCODE -ne 0) { throw 'Sketch build failed' }
$libraryJars = (Get-ChildItem $LibraryRoot -Recurse -Filter '*.jar' | ForEach-Object FullName) -join ';'
$testCp = "$appCp;$testBuild;$libraryJars"
& "$javaBin\javac.exe" -encoding UTF-8 -cp $testCp -d $testBuild "$PSScriptRoot\StabilityTests.java" "$PSScriptRoot\GestureIntegrationTests.java"
if ($LASTEXITCODE -ne 0) { throw 'Test compilation failed' }
& "$javaBin\java.exe" '-Djava.awt.headless=true' -cp $testCp StabilityTests
if ($LASTEXITCODE -ne 0) { throw 'Regression test failed' }
& "$javaBin\java.exe" '-Djava.awt.headless=true' -cp $testCp GestureIntegrationTests
if ($LASTEXITCODE -ne 0) { throw 'Gesture integration test failed' }
Write-Output "Build retained at $testBuild"
