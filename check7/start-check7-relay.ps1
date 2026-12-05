[CmdletBinding()]
param(
    [string]$PeerIP = '',
    [string]$Distro = '',
    [switch]$CleanupOnly,
    [switch]$PlanOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-RelayPacketKind {
    param([byte[]]$Payload, [string]$SenderIP, [string]$PeerIP, [string]$Nonce)
    if ($SenderIP -ne $PeerIP) { return [pscustomobject]@{Kind='ignore'; Token=''} }
    $text = [Text.Encoding]::ASCII.GetString($Payload)
    if ($text -match '^CHECK7-RELAY/1 (HELLO|ACK) ([a-f0-9]{32})$') {
        $verb, $token = $Matches[1], $Matches[2]
        if ($verb -eq 'HELLO') { return [pscustomobject]@{Kind='hello'; Token=$token} }
        if ($token -eq $Nonce) { return [pscustomobject]@{Kind='ready'; Token=$token} }
        return [pscustomobject]@{Kind='ignore'; Token=''}
    }
    if ($text.StartsWith('CHECK7-RELAY/1 ')) { return [pscustomobject]@{Kind='ignore'; Token=''} }
    return [pscustomobject]@{Kind='forward'; Token=''}
}

function Invoke-RelayPacket {
    param($Client, [byte[]]$Payload, [Net.IPEndPoint]$Sender,
          [Net.IPEndPoint]$WslTarget, [string]$PeerIP, [string]$Nonce)
    $packet = Get-RelayPacketKind -Payload $Payload -SenderIP $Sender.Address.ToString() `
        -PeerIP $PeerIP -Nonce $Nonce
    if ($packet.Kind -eq 'hello') {
        $reply = [Text.Encoding]::ASCII.GetBytes('CHECK7-RELAY/1 ACK ' + $packet.Token)
        [void]$Client.Send($reply, $reply.Length, $Sender)
    } elseif ($packet.Kind -eq 'forward') {
        [void]$Client.Send($Payload, $Payload.Length, $WslTarget)
    }
    return $packet.Kind
}

function Remove-RelayRule {
    param([string]$Name)
    if ($Name -notmatch '^Check7-Relay-UDP-[a-f0-9]{32}$') {
        throw 'Refusing to remove an unrelated firewall rule.'
    }
    $rules = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop |
        Where-Object { $_.Name -eq $Name })
    if ($rules.Count) {
        Remove-NetFirewallRule -Name $Name -PolicyStore PersistentStore -ErrorAction Stop
    }
}

if ($PlanOnly) {
    Write-Output 'PLAN ONLY: no sockets, firewall rules, WSL settings, or files will be changed.'
    Write-Output "Listen on Windows UDP 3012/3022; allow inbound packets only from $PeerIP."
    Write-Output 'Forward peer Ethernet frames to the same UDP port in WSL; WSL outbound traffic keeps using NAT.'
    Write-Output 'Probe Windows-to-Windows UDP first. Keep this window open during the lab.'
    return
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script in Windows PowerShell as Administrator.'
}
$statePath = Join-Path $PSScriptRoot 'check7-relay-state.json'
if (Test-Path -LiteralPath $statePath) {
    $saved = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    if ($saved.ComputerName -ne $env:COMPUTERNAME -or $saved.UserProfile -ne $env:USERPROFILE) {
        throw 'The relay state belongs to another computer or Windows user.'
    }
    if (-not $CleanupOnly) {
        throw 'An old relay state exists. Stop its window, then run this script with -CleanupOnly.'
    }
    Remove-RelayRule -Name $saved.RuleName
    Remove-Item -LiteralPath $statePath
    Write-Output 'RELAY CLEANUP COMPLETE.'
    return
} elseif ($CleanupOnly) {
    Write-Output 'No relay state is recorded.'
    return
}

$peerAddress = $null
if (-not [Net.IPAddress]::TryParse($PeerIP, [ref]$peerAddress) -or
    $peerAddress.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork -or
    [Net.IPAddress]::IsLoopback($peerAddress) -or $PeerIP -eq '0.0.0.0') {
    throw 'Specify the other computer''s real IPv4 address with -PeerIP.'
}
$distroArgs = @()
if ($Distro) { $distroArgs = @('-d', $Distro) }
$routeText = @(& wsl.exe @distroArgs --exec ip -j -4 route get $PeerIP)
if ($LASTEXITCODE -ne 0) { throw 'Cannot query the WSL route. Make sure WSL has its NAT network.' }
$routeValue = ($routeText -join "`n") | ConvertFrom-Json
$routes = @($routeValue)
if ($routes.Count -ne 1 -or $routes[0].PSObject.Properties.Name -notcontains 'prefsrc' -or
    $routes[0].PSObject.Properties.Name -notcontains 'gateway') {
    throw 'The WSL route has no NAT source/gateway. Send the route output for diagnosis.'
}
$wslIP = [string]$routes[0].prefsrc
$gatewayIP = [string]$routes[0].gateway
$localAddresses = @([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
    ForEach-Object { $_.GetIPProperties().UnicastAddresses } |
    Where-Object { $_.Address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork } |
    ForEach-Object { $_.Address.ToString() })
if ($localAddresses -notcontains $gatewayIP -or $localAddresses -contains $wslIP) {
    throw 'This entry point expects WSL NAT with a Windows-host gateway. No settings were changed.'
}

$entries = [Collections.Generic.List[object]]::new()
$nonce = [Guid]::NewGuid().ToString('N')
$ruleName = 'Check7-Relay-UDP-' + $nonce
$stateWritten = $false
try {
    foreach ($port in @(3012,3022)) {
        $client = [Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
        try {
            $client.ExclusiveAddressUse = $true
            $client.Client.ReceiveBufferSize = 4 * 1024 * 1024
            $client.Client.SendBufferSize = 4 * 1024 * 1024
            $client.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any, $port))
        } catch { $client.Close(); throw }
        $peerPort = if ($port -eq 3012) { 3022 } else { 3012 }
        $entries.Add([pscustomobject]@{
            Port=$port; Client=$client; Ready=$false; Frames=[long]0
            Peer=[Net.IPEndPoint]::new($peerAddress,$peerPort)
            Wsl=[Net.IPEndPoint]::new([Net.IPAddress]::Parse($wslIP),$port)
        })
    }
    [ordered]@{
        ComputerName=$env:COMPUTERNAME; UserProfile=$env:USERPROFILE
        RuleName=$ruleName; PeerIP=$PeerIP; WslIP=$wslIP; ProcessId=$PID
    } | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
    $stateWritten = $true
    New-NetFirewallRule -Name $ruleName -DisplayName 'Check7 NAT UDP relay' `
        -Direction Inbound -Action Allow -Protocol UDP -LocalPort 3012,3022 `
        -RemoteAddress $PeerIP -Profile Any | Out-Null

    Write-Output "RELAY_STARTED: peer=$PeerIP WSL=$wslIP WindowsGateway=$gatewayIP"
    Write-Output 'PEER_WINDOWS_UDP=WAITING'
    Write-Output 'Keep this window open. Start the same relay on the other computer with your Windows IPv4.'
    Write-Output 'Press Ctrl+C here after all lab tests to close the relay and remove its firewall rule.'
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $lastHello = -2.0
    $lastStatus = 0.0
    $announced = $false
    $ignored = [long]0
    $hello = [Text.Encoding]::ASCII.GetBytes('CHECK7-RELAY/1 HELLO ' + $nonce)
    while ($true) {
        $didWork = $false
        foreach ($entry in $entries) {
            try {
                $count = 0
                while ($entry.Client.Available -gt 0 -and $count -lt 128) {
                    $sender = [Net.IPEndPoint]::new([Net.IPAddress]::Any,0)
                    [byte[]]$payload = $entry.Client.Receive([ref]$sender)
                    $action = Invoke-RelayPacket -Client $entry.Client -Payload $payload `
                        -Sender $sender -WslTarget $entry.Wsl -PeerIP $PeerIP -Nonce $nonce
                    if ($action -eq 'ready' -and -not $entry.Ready) {
                        $entry.Ready = $true
                        Write-Output ("UDP_PORT_{0}=READY" -f $entry.Port)
                    } elseif ($action -eq 'forward') { $entry.Frames++ }
                    elseif ($action -eq 'ignore') { $ignored++ }
                    $count++
                    $didWork = $true
                }
            } catch {
                $cause = $_.Exception.GetBaseException()
                if ($cause -isnot [Net.Sockets.SocketException] -or $cause.ErrorCode -ne 10054) { throw }
            }
        }
        $now = $clock.Elapsed.TotalSeconds
        if ($now - $lastHello -ge 1.0) {
            foreach ($entry in $entries) {
                try { [void]$entry.Client.Send($hello,$hello.Length,$entry.Peer) }
                catch {
                    $cause = $_.Exception.GetBaseException()
                    if ($cause -isnot [Net.Sockets.SocketException] -or $cause.ErrorCode -ne 10054) { throw }
                }
            }
            $lastHello = $now
        }
        if (-not $announced -and @($entries | Where-Object { -not $_.Ready }).Count -eq 0) {
            Write-Output 'PEER_WINDOWS_UDP=READY'
            Write-Output 'Now run the original group7.py commands in WSL on both computers.'
            $announced = $true
        }
        if ($now - $lastStatus -ge 10.0) {
            $frames = ($entries | Measure-Object -Property Frames -Sum).Sum
            Write-Output ("STATUS: peerReady={0} forwardedToWSL={1} ignored={2}" -f $announced,$frames,$ignored)
            $lastStatus = $now
        }
        if (-not $didWork) { Start-Sleep -Milliseconds 2 }
    }
} finally {
    foreach ($entry in $entries) { $entry.Client.Close() }
    if ($stateWritten) {
        try {
            Remove-RelayRule -Name $ruleName
            Remove-Item -LiteralPath $statePath
            Write-Output 'RELAY STOPPED: sockets closed and this relay''s firewall rule removed.'
        } catch {
            Write-Warning "Relay rule cleanup needs attention. Keep $statePath and run this script with -CleanupOnly."
        }
    }
}
