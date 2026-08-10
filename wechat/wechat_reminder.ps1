param(
    [string]$Test = ''
)

$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
$configPath = Join-Path $dir 'config.json'
$logPath = Join-Path $dir 'sent_log.json'
$txtLog = Join-Path $dir 'wechat_log.txt'

$config = Get-Content $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
$now = Get-Date
$today = $now.ToString('yyyy-MM-dd')
$nowMin = $now.Hour * 60 + $now.Minute

$sent = @()
if (Test-Path $logPath) {
    try { $sent = @(Get-Content $logPath -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { $sent = @() }
}

$script:tokenCache = $null

function Log-Text([string]$m) {
    Add-Content -Path $txtLog -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) -Encoding UTF8
}

function Send-Webhook([string]$url, [string]$content) {
    $body = @{ msgtype = 'text'; text = @{ content = $content } } | ConvertTo-Json -Depth 5
    try {
        $resp = Invoke-RestMethod -Uri $url -Method Post -ContentType 'application/json; charset=utf-8' -Body $body
        if ($resp.errcode -eq 0) { return $true }
        Log-Text ("webhook failed: " + $resp.errcode + " " + $resp.errmsg)
    } catch {
        Log-Text ("webhook error: " + $_.Exception.Message)
    }
    return $false
}

function Get-Token {
    $wc = $config.wechat
    $r = Invoke-RestMethod -Uri ("https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=" + $wc.appid + "&secret=" + $wc.secret)
    if ($r.access_token) { return $r.access_token }
    Log-Text ("token error: " + $r.errcode + " " + $r.errmsg)
    return $null
}

function Ensure-Token {
    if (-not $script:tokenCache) { $script:tokenCache = Get-Token }
    return $script:tokenCache
}

function Send-Wechat([string]$token, [string]$botName, [string]$content) {
    $wc = $config.wechat
    $body = @{
        touser      = $wc.openid
        template_id = $wc.template_id
        data        = @{
            first   = @{ value = $botName }
            content = @{ value = $content }
            remark  = @{ value = $wc.remark }
        }
    } | ConvertTo-Json -Depth 6
    try {
        $resp = Invoke-RestMethod -Uri ("https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=" + $token) -Method Post -ContentType 'application/json' -Body $body
        if ($resp.errcode -eq 0) { return $true }
        Log-Text ("send failed: " + $resp.errcode + " " + $resp.errmsg)
    } catch {
        Log-Text ("send error: " + $_.Exception.Message)
    }
    return $false
}

function Make-Message($botKey, $type) {
    $tmpl = $config.templates.$botKey.$type
    if (-not $tmpl) { return $null }
    $arr = @($tmpl)
    if ($arr.Count -eq 0) { return $null }
    return $arr[(Get-Random -Maximum $arr.Count)]
}

function Send-BotMessage($bot, $msg) {
    if ($bot.webhook) {
        return Send-Webhook $bot.webhook $msg
    }
    $tok = Ensure-Token
    if ($tok) { return Send-Wechat $tok $bot.name $msg }
    return $false
}

foreach ($botKey in @('zzx', 'sxh')) {
    $bot = $config.$botKey
    foreach ($item in $bot.schedule) {
        $key = "$today|$botKey|$($item.time)"
        $already = @($sent | Where-Object { $_.key -eq $key })
        $parts = $item.time -split ':'
        $targetMin = [int]$parts[0] * 60 + [int]$parts[1]
        $diff = $nowMin - $targetMin
        if ($diff -ge 0 -and $diff -lt 5 -and $already.Count -eq 0) {
            $msg = Make-Message $botKey $item.type
            if ($msg) {
                $ok = Send-BotMessage $bot $msg
                $sent += @{ key = $key; bot = $botKey; type = $item.type; time = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); ok = $ok }
                Log-Text ("sent " + $botKey + " " + $item.type + " ok=" + $ok)
            }
        }
    }
}

if ($Test) {
    $bot = $config.$Test
    if (-not $bot) { Write-Output 'unknown bot. use zzx or sxh.' }
    else {
        $msg = Make-Message $Test 'care'
        if ($msg) {
            $ok = Send-BotMessage $bot $msg
            Write-Output ("test message sent, ok=" + $ok)
        }
    }
}

if ($sent.Count -gt 0) {
    $sent | ConvertTo-Json -Depth 5 | Set-Content -Path $logPath -Encoding UTF8
}
