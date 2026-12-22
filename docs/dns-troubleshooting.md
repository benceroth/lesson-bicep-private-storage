# DNS troubleshooting: "the private endpoint exists but it does not work"

Rule of thumb: **resolve first, then connect.** A name-resolution failure can look like a firewall problem.

Run the private-path checks from a machine *inside* the VNet (or one that uses its DNS path). An outside lookup shows the public view; it does not verify private DNS.

## Decision tree

```mermaid
flowchart TD
  A["nslookup &lt;account&gt;.blob.core.windows.net<br/>from inside the VNet"] --> B{"Answer?"}
  B -- "expected private endpoint IP" --> C["Name resolves to the expected address.<br/>Check endpoint approval, connectivity and data authorization next."]
  B -- "public IP" --> D{"Does the CNAME chain include<br/>privatelink.blob.core.windows.net?"}
  B -- "NXDOMAIN / timeout" --> N["Check private-zone records, the VNet link and resolver reachability.<br/>If custom DNS is used, check its forwarding path."]
  D -- "no" --> E["Storage is not returning the privatelink alias:<br/>check the private endpoint exists and is Approved."]
  D -- "yes" --> F{"Private DNS zone<br/>privatelink.blob.core.windows.net exists?"}
  F -- "no" --> G["Create it (variants/no-dns-zone.bicep is this failure)."]
  F -- "yes" --> H{"Zone linked to this VNet?<br/>(virtualNetworkLinks)"}
  H -- "no" --> I["Add the VNet link."]
  H -- "yes" --> J{"A record for the account in the zone?"}
  J -- "no" --> K["Add a DNS zone group to the private endpoint<br/>(creates and maintains the record)."]
  J -- "yes" --> L{"VNet uses custom DNS servers?"}
  L -- "yes" --> M["Forward the zone (or the public zone name) to Azure DNS<br/>168.63.129.16 from those servers; check conditional forwarders."]
  L -- "no" --> O["Check for a stale cache (client or resolver), or a<br/>hosts-file override. Remove the override; fix DNS instead."]
```

## Commands

```bash
# Inside the VNet
nslookup stharbor<id>.blob.core.windows.net
getent ahostsv4 stharbor<id>.blob.core.windows.net
```

```powershell
# From anywhere with az login: is the zone, link, zone group and A record there?
az network private-dns zone show -g rg-harbor-prod -n privatelink.blob.core.windows.net
az network private-dns link vnet list -g rg-harbor-prod -z privatelink.blob.core.windows.net
az network private-endpoint dns-zone-group list -g rg-harbor-prod --endpoint-name pe-harbor-blob-prod
az network private-dns record-set a list -g rg-harbor-prod -z privatelink.blob.core.windows.net
```

`verify/assert-config.ps1` (checks C4-C7) runs these for you.

## Why the symptom is misleading

With `publicNetworkAccess: Disabled` and no private zone, the client resolves a public address, reaches the public endpoint, and is refused by the storage firewall. The error says the request is "not authorized", so people widen the firewall or add RBAC. Neither helps. Resolving the name first tells you which problem you have.

## Do not

- Add a permanent hosts-file entry. It bypasses the problem on one machine and hides it everywhere else.
- Re-enable public network access "to test". You lose the control you are trying to verify.

## Hybrid and custom DNS

If on-premises or custom DNS servers answer for the VNet, they must forward queries for the storage name (or the `privatelink` zone) to Azure DNS (168.63.129.16) from inside the VNet, or use Azure DNS Private Resolver. This repo does not deploy that; see [limits.md](limits.md).
