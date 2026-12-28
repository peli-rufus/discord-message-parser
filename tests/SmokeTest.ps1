$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$parser = Join-Path $root 'Format-DiscordMessages.ps1'
$fixture = Join-Path $root 'examples/messages.synthetic.json'
$temp = Join-Path ([IO.Path]::GetTempPath()) ("discord-parser-test-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $temp | Out-Null

try {
    $txt = Join-Path $temp 'transcript.txt'
    $csv = Join-Path $temp 'metadata.csv'
    $null = & $parser -InputPath $fixture -OutputPath $txt -CsvPath $csv
    $lines = @(Get-Content -LiteralPath $txt)
    $rows = @(Import-Csv -LiteralPath $csv)
    if ($lines.Count -ne 3 -or $rows.Count -ne 3) { throw 'Expected three messages.' }
    if (($rows.MessageId -join ',') -ne '1001,1002,1003') { throw 'Chronological ordering failed.' }
    if ($rows[2].Timestamp_UTC -ne '2026-01-01 10:02:30.123') { throw 'UTC conversion or fractional timestamp failed.' }
    if ($rows[2].EditedTimestamp -ne '2026-01-01 10:03:00.000') { throw 'Edited timestamp conversion failed.' }
    if ($rows[1].DisplayName -ne 'example_recruiter') { throw 'Display name fallback failed.' }
    if ($lines[0] -notlike '[[]2026-01-01 10:00:00.000 UTC]*') { throw 'Transcript formatting failed.' }

    $single = Join-Path $temp 'single.json'
    @((Get-Content -Raw -LiteralPath $fixture | ConvertFrom-Json)[0]) | ConvertTo-Json -Depth 8 -AsArray | Set-Content -LiteralPath $single
    $singleLine = @(& $parser -InputPath $single)
    if ($singleLine.Count -ne 1) { throw 'Single message failed.' }
    Write-Output 'PASS: chronological sort, UTC conversion, edited timestamp, author fallback, transcript and single-message input.'
}
finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
