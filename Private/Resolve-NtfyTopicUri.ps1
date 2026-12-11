function Resolve-NtfyTopicUri {
    [CmdletBinding()]
    [OutputType([uri])]
    param(
        [Parameter(Mandatory)]
        [uri]$Server,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Topic
    )

    $serverUri = Resolve-NtfyServerUri -Server $Server
    $builder = [System.UriBuilder]::new($serverUri)
    $builder.Path = $builder.Path.TrimEnd('/') + '/' + [System.Uri]::EscapeDataString($Topic)

    return $builder.Uri
}
