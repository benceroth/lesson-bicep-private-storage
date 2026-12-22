# Pure result parser shared by live orchestration and offline regression checks.
function Assert-RemoteProbe([string] $Message, [int] $ExpectedExit = 0, [switch] $ExpectDnsFailure) {
  $codes = [regex]::Matches($Message, '(?m)^HARBOR_PROBE_EXIT=(\d+)\s*$')
  if ($codes.Count -ne 1) { throw 'Remote probe did not return exactly one exit marker.' }
  $actual = [int]$codes[0].Groups[1].Value
  if ($actual -ne $ExpectedExit) { throw "Remote probe exit $actual; expected $ExpectedExit." }
  if ($actual -eq 0 -and $Message -match '(?m)^FAIL\s') { throw 'Remote probe claims success but contains a failed check.' }
  if ($actual -ne 0) {
    if (-not $ExpectDnsFailure -or $Message -notmatch '(?m)^FAIL\s+DNS did not return') {
      throw 'A negative probe must demonstrate the intended DNS failure.'
    }
    $unexpected = @($Message -split '\r?\n' | Where-Object { $_ -match '^FAIL\s' -and $_ -notmatch '^FAIL\s+(DNS did not return|blob list returned HTTP)' })
    if ($unexpected.Count) { throw 'Negative probe also failed an unrelated check.' }
  }
}
