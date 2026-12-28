<#
.SYNOPSIS
    Formats a recovered Discord message JSON array as a chronological transcript.
.DESCRIPTION
    Reads local JSON and writes messages oldest to newest, normalized to UTC.
    Optionally exports a text transcript and CSV metadata. The input is not modified.
.PARAMETER InputPath
    Path to a recovered message JSON array.
.PARAMETER OutputPath
    Optional readable transcript (.txt).
.PARAMETER CsvPath
    Optional metadata CSV (.csv). Import as text in spreadsheet software.
.EXAMPLE
    .\Format-DiscordMessages.ps1 -InputPath "C:\Cases\evidence\messages.json" -OutputPath "C:\Cases\output\messages_readable.txt" -CsvPath "C:\Cases\output\messages_metadata.csv"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,
    [string]$OutputPath,
    [string]$CsvPath
)

$ErrorActionPreference = 'Stop'

function ConvertTo-UtcTimestamp {
    param([Parameter(Mandatory = $true)]$Value)

    if ($Value -is [datetimeoffset]) {
        return $Value.UtcDateTime
    }
    if ($Value -is [datetime]) {
        if ($Value.Kind -eq [DateTimeKind]::Unspecified) {
            return [datetime]::SpecifyKind($Value, [DateTimeKind]::Utc)
        }
        return $Value.ToUniversalTime()
    }

    $parsed = [datetimeoffset]::Parse(
        [string]$Value,
        [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AssumeUniversal
    )
    return $parsed.UtcDateTime
}

function Format-UtcTimestamp {
    param([datetime]$Value)
    return $Value.ToString('yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture)
}

try {
    if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
        throw "Input file not found: $InputPath"
    }

    # Prevent accidentally overwriting evidence or using the same output path twice.
    $inputFull = (Get-Item -LiteralPath $InputPath).FullName
    $destinations = @{}
    foreach ($destination in @($OutputPath, $CsvPath)) {
        if (-not $destination) { continue }
        $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($destination)
        if ($full -eq $inputFull -or $destinations.ContainsKey($full)) {
            throw "Input and output paths must be different: $destination"
        }
        if (Test-Path -LiteralPath $full) {
            throw "Output already exists. Choose a new path: $destination"
        }
        $destinations[$full] = $true
    }

    $raw = Get-Content -LiteralPath $InputPath -Raw -Encoding UTF8
    if (-not $raw -or -not $raw.TrimStart().StartsWith('[')) {
        throw 'Expected a JSON array of Discord message objects.'
    }
    $messages = @($raw | ConvertFrom-Json -ErrorAction Stop)
    if ($messages.Count -eq 0) {
        Write-Warning 'No messages found in the input file.'
        return
    }

    $records = foreach ($msg in $messages) {
        if (-not $msg -or -not $msg.timestamp -or -not $msg.author) {
            throw 'Message is missing a timestamp or author.'
        }
        $utc = ConvertTo-UtcTimestamp -Value $msg.timestamp
        $edited = if ($msg.edited_timestamp) { ConvertTo-UtcTimestamp -Value $msg.edited_timestamp } else { $null }
        $displayName = if ($msg.author.global_name) { $msg.author.global_name } else { $msg.author.username }
        [PSCustomObject]@{
            Message = $msg
            Utc = $utc
            Edited = $edited
            DisplayName = $displayName
        }
    }
    $sorted = @($records | Sort-Object -Property Utc)
    $lines = foreach ($record in $sorted) {
        $msg = $record.Message
        $ts = Format-UtcTimestamp -Value $record.Utc
        $editedTag = if ($record.Edited) { " (edited $(Format-UtcTimestamp -Value $record.Edited) UTC)" } else { '' }
        "[$ts UTC] $($record.DisplayName) ($($msg.author.username))${editedTag}: $($msg.content)"
    }

    $lines | Write-Output
    if ($OutputPath) {
        $lines | Out-File -LiteralPath $OutputPath -Encoding UTF8
        Write-Host "Transcript written to: $OutputPath" -ForegroundColor Green
    }
    if ($CsvPath) {
        $csvRows = foreach ($record in $sorted) {
            $msg = $record.Message
            [PSCustomObject]@{
                MessageId       = $msg.id
                ChannelId       = $msg.channel_id
                Timestamp_UTC   = Format-UtcTimestamp -Value $record.Utc
                EditedTimestamp = if ($record.Edited) { Format-UtcTimestamp -Value $record.Edited } else { '' }
                AuthorId        = $msg.author.id
                Username        = $msg.author.username
                DisplayName     = $record.DisplayName
                Content         = $msg.content
                Pinned          = $msg.pinned
            }
        }
        $csvRows | Export-Csv -LiteralPath $CsvPath -NoTypeInformation -Encoding UTF8
        Write-Host "Metadata CSV written to: $CsvPath" -ForegroundColor Green
    }
}
catch {
    Write-Error "Discord message parsing failed: $($_.Exception.Message)"
    exit 1
}
