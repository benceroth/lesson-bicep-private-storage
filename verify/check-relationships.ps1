# Mutate compiled declarations, proving that decoy relationships cannot satisfy the checklist.
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path "$PSScriptRoot/..").Path
$buildDir = Join-Path $RepoRoot '.build'
New-Item -ItemType Directory -Force $buildDir | Out-Null
. "$PSScriptRoot/controls.ps1"
$json = az bicep build --file "$RepoRoot/main.bicep" --stdout --only-show-errors
if ($LASTEXITCODE -ne 0) { throw 'Unable to compile relationship fixture.' }
$baseline = $json | ConvertFrom-Json
if (@((Get-TemplateControls $baseline).Values | Where-Object { -not $_ }).Count) { throw 'Baseline is not clean.' }
$cases = @(
  @{ Control='NsgDenyOtherVnet'; Type='Microsoft.Network/networkSecurityGroups'; Mutate={ param($r) ($r.properties.securityRules | Where-Object name -eq 'Deny-Other-Vnet-In').properties.protocol='Tcp' } },
  @{ Control='NsgAttachedToApp'; Type='Microsoft.Network/virtualNetworks/subnets'; Mutate={ param($r) if ($r.name -like '*snet-app*') { $r.properties.networkSecurityGroup.id='decoy-nsg' } } },
  @{ Control='PrivateEndpointBlob'; Type='Microsoft.Network/privateEndpoints'; Mutate={ param($r) $r.properties.privateLinkServiceConnections[0].properties.privateLinkServiceId='decoy-account' } },
  @{ Control='DnsVnetLink'; Type='Microsoft.Network/privateDnsZones/virtualNetworkLinks'; Mutate={ param($r) $r.properties.virtualNetwork.id='decoy-vnet' } },
  @{ Control='DnsZoneGroup'; Type='Microsoft.Network/privateEndpoints/privateDnsZoneGroups'; Mutate={ param($r) $r.properties.privateDnsZoneConfigs[0].properties.privateDnsZoneId='decoy-zone' } }
)
foreach ($case in $cases) {
  $arm = $json | ConvertFrom-Json
  foreach ($resource in (Get-Resources $arm $case.Type)) { & $case.Mutate $resource }
  if ((Get-TemplateControls $arm)[$case.Control]) { throw "Missed relationship mutation: $($case.Control)" }
}
Write-Host 'PASS: five relationship/deny-rule mutations rejected.'
