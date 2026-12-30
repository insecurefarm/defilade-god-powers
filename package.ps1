$ErrorActionPreference = 'Stop'
$modId = 'defilade_god_power'
$source = Join-Path $PSScriptRoot "mods\$modId"
$manifest = Get-Content -Raw -LiteralPath (Join-Path $source 'mod.json') | ConvertFrom-Json
if ($manifest.id -ne $modId -or $manifest.entry -ne 'main.gd' -or $manifest.version -notmatch '^\d+\.\d+\.\d+$') {
    throw 'Check the mod ID, entry and version in mod.json.'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$target = Join-Path $PSScriptRoot 'dist'
[void][System.IO.Directory]::CreateDirectory($target)
$archive = Join-Path $target "God-Powers-$($manifest.version).zip"
$files = @('mod.json', 'main.gd', 'panel.gd', 'structures.gd', 'missile.gd', 'warthog.gd', 'settings.cfg', 'README.txt', 'LICENSE')
$buffer = [System.IO.MemoryStream]::new()
try {
    $zip = [System.IO.Compression.ZipArchive]::new($buffer, [System.IO.Compression.ZipArchiveMode]::Create, $true)
    try {
        foreach ($name in $files) {
            $path = Join-Path $source $name
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $path, "mods/$modId/$name")
        }
    } finally {
        $zip.Dispose()
    }
    [System.IO.File]::WriteAllBytes($archive, $buffer.ToArray())
} finally {
    $buffer.Dispose()
}

$zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
try {
    if ($zip.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP contents' }
    foreach ($name in $files) {
        $entry = $zip.GetEntry("mods/$modId/$name")
        if (!$entry) { throw "Missing $name in ZIP" }
        $stream = $entry.Open()
        try {
            $original = Get-FileHash -LiteralPath (Join-Path $source $name)
            if ((Get-FileHash -InputStream $stream).Hash -ne $original.Hash) { throw "Mismatch in $name" }
            Write-Output "Verified $($entry.FullName)"
        } finally {
            $stream.Dispose()
        }
    }
} finally {
    $zip.Dispose()
}
Write-Output $archive
