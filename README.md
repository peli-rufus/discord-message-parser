# Discord Message Parser

A lightweight PowerShell utility for converting recovered Discord message JSON into a chronological, human-readable transcript and optional CSV metadata for digital forensics and incident response (DFIR).

Built while investigating a recruitment-themed social engineering scenario in a Hack The Box Sherlock lab. This repository contains only the parser and synthetic example data; no real case evidence, cached conversations, tokens, or malicious URLs are included.

## Why this exists

Discord's cached API responses may include message arrays with timestamps, author identifiers, channel identifiers, and message content. Reading raw JSON during an investigation can be time-consuming. This parser helps analysts reconstruct conversations and correlate them with browser history, endpoint logs, registry artifacts, and other evidence.

```mermaid
flowchart LR
    A[Recovered cache copy] --> B[Export message JSON]
    B --> C[Format-DiscordMessages.ps1]
    C --> D[Chronological transcript]
    C --> E[CSV metadata]
    D --> F[Analyst review and timeline correlation]
    E --> F
```

## Requirements

- PowerShell 5.1 or PowerShell 7+
- A local JSON array containing Discord message objects
- Read access to the source and write access to a separate output folder

No external modules, API credentials, or network access are required.

## Getting started

1. Work from a forensic copy of the relevant Discord cache, not the live application.
2. If you have a compatible Chromium cache, use a cache viewer such as ChromeCacheView to locate and export cached Discord message responses. A cache may be incomplete; some conversations will not be recoverable.
3. Save the response as a JSON file. The parser expects a top-level array, with a message timestamp and author object per entry.
4. Open PowerShell in the repository directory. Run:

```powershell
.\Format-DiscordMessages.ps1 -InputPath "C:\path\to\messages.json" -OutputPath "C:\path\to\messages_readable.txt" -CsvPath "C:\path\to\messages_metadata.csv"
```

On macOS/Linux with PowerShell 7, use `./Format-DiscordMessages.ps1` and appropriate local paths.

### Try the synthetic data

```powershell
.\Format-DiscordMessages.ps1 -InputPath ".\examples\messages.synthetic.json"
```

Expected output:

```text
[2026-01-01 10:00:00.000 UTC] Example Analyst (analyst): Hello! Can you share more details?
[2026-01-01 10:01:00.000 UTC] example_recruiter (example_recruiter): The role is remote. Here is the role description.
[2026-01-01 10:02:30.123 UTC] Example Analyst (analyst) (edited 2026-01-01 10:03:00.000 UTC): Thanks. I will review the details.
```

### Parameters

| Parameter | Required | Description |
| --- | --- | --- |
| InputPath | Yes | Local recovered message JSON |
| OutputPath | No | Text transcript path |
| CsvPath | No | CSV metadata path |

With only InputPath, the transcript is printed to the console. Output paths must not already exist, so existing evidence and reports are not overwritten by accident.

## CSV fields

MessageId, ChannelId, Timestamp_UTC, EditedTimestamp, AuthorId, Username, DisplayName, Content, Pinned. Both timestamp fields are UTC, and fractional seconds are retained to milliseconds; sort order is based on the parsed timestamp. Display name falls back to the username when absent.

## Investigation considerations

- Preserve the original cache and exported JSON, including hashes and acquisition details. A formatted transcript is a derived artifact, not a substitute for the original evidence or chain-of-custody records.
- Correlate timestamps with independent sources; cached messages do not establish that a link was opened or a command executed.
- Treat recovered message contents as untrusted. Do not follow links or execute commands. CSV fields are preserved for forensic fidelity; spreadsheet programs may interpret formula-like text. Import all fields as text or use a plain-text CSV reader.
- Only analyze data you are authorized to access. Do not commit real conversations, credentials, or incident artifacts.
- The script parses exported messages only; it does not query Discord, decrypt the cache, or recover deleted messages.

## Tests

A synthetic smoke test is provided:

```powershell
pwsh -NoProfile -File ./tests/SmokeTest.ps1
```

## License

MIT. See [LICENSE](LICENSE).
