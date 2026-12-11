function Resolve-NtfyServerUri {
    [CmdletBinding()]
    [OutputType([uri])]
    param(
        [Parameter(Mandatory)]
        [uri]$Server
    )

    $value = $Server.OriginalString.Trim()

    # A bare host such as 'ntfy.sh' or 'localhost:8080' has no scheme; assume HTTPS.
    # Anything else of the form 'scheme:...' (for example 'mailto:x') is left alone and rejected below.
    if ($value -notmatch '^[A-Za-z][A-Za-z0-9+.-]*:(?!\d)') {
        $value = "https://$value"
    }

    $candidate = $null
    if (-not [uri]::TryCreate($value, [System.UriKind]::Absolute, [ref]$candidate) -or
        $candidate.Scheme -notin @('http', 'https') -or
        [string]::IsNullOrEmpty($candidate.Host)) {
        throw [System.ArgumentException]::new(
            "'$($Server.OriginalString)' is not a valid ntfy server. Use an http(s) URL such as 'https://ntfy.sh'.",
            'Server'
        )
    }

    if ($candidate.UserInfo -or $candidate.Query -or $candidate.Fragment) {
        throw [System.ArgumentException]::new(
            "The ntfy server URL '$($Server.OriginalString)' must not contain credentials, a query string or a fragment. Use -Token for authentication.",
            'Server'
        )
    }

    $builder = [System.UriBuilder]::new($candidate)
    $builder.Path = $builder.Path.TrimEnd('/') + '/'

    return $builder.Uri
}
