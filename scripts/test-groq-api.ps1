$secureKey = Read-Host "Paste Groq API key (input is hidden)" -AsSecureString
$keyPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKey)

try {
    $apiKey = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($keyPointer)
    $body = @{
        model = "qwen/qwen3.6-27b"
        messages = @(
            @{
                role = "user"
                content = @(
                    @{
                        type = "text"
                        text = "Return JSON only: {`"status`":`"ok`"}"
                    }
                )
            }
        )
        response_format = @{ type = "json_object" }
        temperature = 0
        max_completion_tokens = 50
        reasoning_effort = "none"
    } | ConvertTo-Json -Depth 10

    try {
        $response = Invoke-WebRequest `
            -UseBasicParsing `
            -Uri "https://api.groq.com/openai/v1/chat/completions" `
            -Method Post `
            -Headers @{ Authorization = "Bearer $apiKey" } `
            -ContentType "application/json" `
            -Body $body
        Write-Host ""
        Write-Host "SUCCESS HTTP $($response.StatusCode)" -ForegroundColor Green
        Write-Host $response.Content
    }
    catch {
        $statusCode = [int]$_.Exception.Response.StatusCode
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $errorBody = $reader.ReadToEnd()
        Write-Host ""
        Write-Host "FAILED HTTP $statusCode" -ForegroundColor Red
        Write-Host $errorBody
    }
}
finally {
    if ($keyPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($keyPointer)
    }
    $apiKey = $null
}

Write-Host ""
Read-Host "Press Enter to close"
