$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/probe-results.ps1"
$cases = @(
  @{ Text="PASS DNS`nHARBOR_PROBE_EXIT=0`n"; Expected=0; Reject=$false },
  @{ Text="FAIL DNS did not return 10.40.3.x`nHARBOR_PROBE_EXIT=1`n"; Expected=1; Dns=$true; Reject=$false },
  @{ Text="FAIL could not get a managed identity token`nHARBOR_PROBE_EXIT=1`n"; Expected=1; Dns=$true; Reject=$true },
  @{ Text="FAIL DNS did not return 10.40.3.x`nFAIL TCP 443 wrong`nHARBOR_PROBE_EXIT=1`n"; Expected=1; Dns=$true; Reject=$true },
  @{ Text="FAIL DNS`nHARBOR_PROBE_EXIT=1`n"; Expected=0; Reject=$true },
  @{ Text="FAIL DNS`nHARBOR_PROBE_EXIT=0`n"; Expected=0; Reject=$true },
  @{ Text='remote command unavailable'; Expected=0; Reject=$true },
  @{ Text="HARBOR_PROBE_EXIT=0`nHARBOR_PROBE_EXIT=0`n"; Expected=0; Reject=$true }
)
foreach ($case in $cases) {
  $rejected = $false
  try { Assert-RemoteProbe $case.Text $case.Expected -ExpectDnsFailure:([bool]$case.Dns) } catch { $rejected = $true }
  if ($rejected -ne $case.Reject) { throw 'Remote-probe result contract regression.' }
}
Write-Host 'PASS: eight remote-probe result contract cases.'
