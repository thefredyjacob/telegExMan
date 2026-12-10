$ErrorActionPreference = "Stop"

if (Test-Path "android") {
    throw "android/ already exists. Refusing to overwrite the existing Android project."
}

flutter create --platforms=android --org com.telegexman --project-name teleg_ex_man .
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

flutter pub get
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Write-Host "Android scaffold generated. Review and commit android/ and pubspec.lock."
