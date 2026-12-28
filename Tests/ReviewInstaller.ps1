# On Windows, follow the launcher's HTTPS policy and ask WinTrust to check the actual publisher.
$ErrorActionPreference = "Stop"
$handler = [Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$client = [Net.Http.HttpClient]::new($handler)
$client.DefaultRequestHeaders.UserAgent.ParseAdd('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) MongilLauncher/0.2')
$client.Timeout = [TimeSpan]::FromMinutes(6)
$client.MaxResponseContentBufferSize = 450000000
$uri = [uri]'https://apis.netmarble.com/cpplauncher/view/launcher/download'
$file = Join-Path ([IO.Path]::GetTempPath()) ("Mongil-" + [guid]::NewGuid() + ".exe")
try {
    foreach ($hop in 0..6) {
        if ($uri.Scheme -ne 'https' -or $uri.Port -ne 443 -or $uri.UserInfo -or $uri.Host -notmatch '(^|\.)netmarble\.com$') { throw "Unexpected redirect" }
        $reply = $client.GetAsync($uri).GetAwaiter().GetResult()
        if ([int]$reply.StatusCode -eq 200) {
            [IO.File]::WriteAllBytes($file,$reply.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult())
            break
        }
        if ([int]$reply.StatusCode -notin 301,302,303,307,308 -or !$reply.Headers.Location) { throw "Publisher download failed" }
        $uri = [uri]::new($uri, $reply.Headers.Location)
    }
    $signature = Get-AuthenticodeSignature -LiteralPath $file
    Write-Output "WinTrust status $($signature.Status)"
    Write-Output "Publisher $($signature.SignerCertificate.Subject)"
    Write-Output "Publisher thumbprint $($signature.SignerCertificate.Thumbprint)"
    Write-Output "Windows download SHA-256 $((Get-FileHash -LiteralPath $file).Hash)"
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '^CN=Netmarble Corporation, O=Netmarble Corporation,') { throw 'Untrusted installer' }
} finally {
    $client.Dispose()
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
}
