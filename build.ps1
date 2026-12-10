$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$packRoot = $projectRoot
$outputPath = Join-Path $projectRoot 'Cobblemon_MissingItems.zip'
$temporaryPath = Join-Path $projectRoot 'Cobblemon_MissingItems.tmp.zip'

if (-not (Test-Path -LiteralPath (Join-Path $packRoot 'pack.mcmeta'))) {
    throw "Missing pack.mcmeta in $packRoot"
}
if (-not (Test-Path -LiteralPath (Join-Path $packRoot 'data'))) {
    throw "Missing data directory in $packRoot"
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (Test-Path -LiteralPath $temporaryPath) {
    Remove-Item -LiteralPath $temporaryPath -Force
}

$archive = [System.IO.Compression.ZipFile]::Open(
    $temporaryPath,
    [System.IO.Compression.ZipArchiveMode]::Create
)
try {
    $files = @(
        Get-Item -LiteralPath (Join-Path $packRoot 'pack.mcmeta')
        Get-ChildItem -LiteralPath (Join-Path $packRoot 'data') -File -Recurse
    )
    foreach ($file in ($files | Sort-Object FullName)) {
        $relativePath = $file.FullName.Substring($packRoot.Length + 1).Replace('\', '/')
        $entry = $archive.CreateEntry($relativePath, [System.IO.Compression.CompressionLevel]::Optimal)
        $inputStream = [System.IO.File]::OpenRead($file.FullName)
        $entryStream = $entry.Open()
        try {
            $inputStream.CopyTo($entryStream)
        }
        finally {
            $entryStream.Dispose()
            $inputStream.Dispose()
        }
    }

    $archive.Dispose()
    $archive = [System.IO.Compression.ZipFile]::OpenRead($temporaryPath)
    $entries = @($archive.Entries | ForEach-Object { $_.FullName })
    if ($entries -notcontains 'pack.mcmeta' -or -not ($entries | Where-Object { $_ -like 'data/*' })) {
        throw 'Generated ZIP does not have the expected datapack root.'
    }
    if ($entries | Where-Object { $_ -match '(^|/)(README|LICENSE|Docs)/' }) {
        throw 'Project documentation must not be included in the distributable ZIP.'
    }
}
finally {
    $archive.Dispose()
}

Move-Item -LiteralPath $temporaryPath -Destination $outputPath -Force
Write-Output "Built $outputPath"
