BeforeAll {
    $modulePath = Join-Path $PSScriptRoot '..' 'PSNtfy.psd1'
    Import-Module $modulePath -Force
}

Describe 'Send-NtfyNotification' {
    It 'builds the expected request and returns a structured response' {
        InModuleScope PSNtfy {
            Mock Invoke-RestMethod {
                [pscustomobject]@{
                    id      = 'abc123'
                    event   = 'message'
                    time    = 1234567890
                    expires = 1234567999
                    message = 'Deployment completed successfully.'
                }
            }

            $result = Send-NtfyNotification `
                -Server 'https://ntfy.example.com/' `
                -Topic 'ops-alerts' `
                -Message 'Deployment completed successfully.' `
                -Title 'Deploy Status' `
                -Priority 4 `
                -Tags 'deploy', 'success' `
                -Click 'https://example.com/build/123' `
                -Delay '10m' `
                -Filename 'build.log' `
                -Markdown

            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -Scope It -ParameterFilter {
                $Method -eq 'POST' -and
                $Uri.AbsoluteUri -eq 'https://ntfy.example.com/ops-alerts' -and
                $Headers.Authorization -eq $null -and
                $Headers.Title -eq 'Deploy Status' -and
                $Headers.Priority -eq '4' -and
                $Headers.Tags -eq 'deploy,success' -and
                $Headers.Click -eq 'https://example.com/build/123' -and
                $Headers.Delay -eq '10m' -and
                $Headers.Filename -eq 'build.log' -and
                $Headers.Markdown -eq 'yes' -and
                $Body -eq 'Deployment completed successfully.' -and
                $ContentType -eq 'text/plain; charset=utf-8'
            }

            $result.PSTypeNames | Should -Contain 'PSNtfy.NotificationResult'
            $result.Server | Should -Be 'https://ntfy.example.com'
            $result.Topic | Should -Be 'ops-alerts'
            $result.Id | Should -Be 'abc123'
            $result.Message | Should -Be 'Deployment completed successfully.'
        }
    }

    It 'sends the token as a bearer Authorization header' {
        InModuleScope PSNtfy {
            Mock Invoke-RestMethod {}

            $null = Send-NtfyNotification -Server 'https://ntfy.example.com' -Topic 'ops' -Message 'hi' -Token 'tk_secret'

            Should -Invoke Invoke-RestMethod -Times 1 -Exactly -Scope It -ParameterFilter {
                $Headers.Authorization -eq 'Bearer tk_secret'
            }
        }
    }

    It 'sends a request for each piped message' {
        InModuleScope PSNtfy {
            Mock Invoke-RestMethod {}

            $null = 'one', 'two', 'three' | Send-NtfyNotification -Server 'https://ntfy.example.com' -Topic 'ops'

            Should -Invoke Invoke-RestMethod -Times 3 -Exactly -Scope It
        }
    }

    It 'does not send a request when WhatIf is used' {
        InModuleScope PSNtfy {
            Mock Invoke-RestMethod {}

            $null = Send-NtfyNotification `
                -Server 'https://ntfy.example.com' `
                -Topic 'ops' `
                -Message 'Skipped message' `
                -WhatIf

            Should -Invoke Invoke-RestMethod -Times 0 -Scope It
        }
    }

    Context 'topic validation' {
        It 'rejects the topic <Topic>' -ForEach @(
            @{ Topic = 'ops alerts' }
            @{ Topic = 'ops/alerts' }
            @{ Topic = 'alerts?x=1' }
            @{ Topic = 'a' * 65 }
        ) {
            InModuleScope PSNtfy -Parameters @{ Topic = $Topic } {
                param($Topic)
                Mock Invoke-RestMethod {}

                { Send-NtfyNotification -Server 'https://ntfy.example.com' -Topic $Topic -Message 'hi' } |
                    Should -Throw -ExpectedMessage '*not a valid ntfy topic*'

                Should -Invoke Invoke-RestMethod -Times 0 -Scope It
            }
        }
    }

    Context 'server handling' {
        It 'sends to <Expected> when the server is <Server>' -ForEach @(
            @{ Server = 'ntfy.sh'; Expected = 'https://ntfy.sh/ops' }
            @{ Server = 'localhost:8080'; Expected = 'https://localhost:8080/ops' }
            @{ Server = 'http://10.0.0.5:8080'; Expected = 'http://10.0.0.5:8080/ops' }
            @{ Server = 'https://example.com/ntfy/'; Expected = 'https://example.com/ntfy/ops' }
            @{ Server = 'https://example.com/ntfy'; Expected = 'https://example.com/ntfy/ops' }
        ) {
            InModuleScope PSNtfy -Parameters @{ Server = $Server; Expected = $Expected } {
                param($Server, $Expected)
                Mock Invoke-RestMethod {}

                $null = Send-NtfyNotification -Server $Server -Topic 'ops' -Message 'hi'

                Should -Invoke Invoke-RestMethod -Times 1 -Exactly -Scope It -ParameterFilter {
                    $Uri.AbsoluteUri -eq $Expected
                }
            }
        }

        It 'rejects the server <Server>' -ForEach @(
            @{ Server = 'ftp://ntfy.example.com' }
            @{ Server = 'https://ntfy.example.com/?topic=x' }
            @{ Server = 'mailto:ops@example.com' }
            @{ Server = 'https://user:pass@ntfy.example.com' }
        ) {
            InModuleScope PSNtfy -Parameters @{ Server = $Server } {
                param($Server)
                Mock Invoke-RestMethod {}

                { Send-NtfyNotification -Server $Server -Topic 'ops' -Message 'hi' } |
                    Should -Throw -ErrorId 'NtfyInvalidServer,Send-NtfyNotification'

                Should -Invoke Invoke-RestMethod -Times 0 -Scope It
            }
        }

        It 'warns when a token is sent over plain HTTP' {
            InModuleScope PSNtfy {
                Mock Invoke-RestMethod {}

                $null = Send-NtfyNotification -Server 'http://ntfy.example.com' -Topic 'ops' -Message 'hi' -Token 'tk' -WarningVariable warnings -WarningAction SilentlyContinue

                $warnings | Should -HaveCount 1
                $warnings[0] | Should -BeLike '*unencrypted HTTP*'
            }
        }

        It 'does not warn when a token is sent over HTTPS' {
            InModuleScope PSNtfy {
                Mock Invoke-RestMethod {}

                $null = Send-NtfyNotification -Server 'https://ntfy.example.com' -Topic 'ops' -Message 'hi' -Token 'tk' -WarningVariable warnings -WarningAction SilentlyContinue

                $warnings | Should -BeNullOrEmpty
            }
        }
    }

    Context 'error handling' {
        It 'surfaces request failures to callers' {
            InModuleScope PSNtfy {
                Mock Invoke-RestMethod {
                    throw [System.Exception]::new('boom')
                }

                {
                    Send-NtfyNotification `
                        -Server 'https://ntfy.example.com' `
                        -Topic 'ops' `
                        -Message 'This should fail' `
                        -ErrorAction Stop
                } | Should -Throw -ErrorId 'NtfyRequestFailed,Send-NtfyNotification'
            }
        }

        It 'includes the HTTP status code and response body in the error' {
            InModuleScope PSNtfy {
                Mock Invoke-RestMethod {
                    $response = [System.Net.Http.HttpResponseMessage]::new([System.Net.HttpStatusCode]::Forbidden)
                    $exception = [Microsoft.PowerShell.Commands.HttpResponseException]::new('Forbidden', $response)
                    $record = [System.Management.Automation.ErrorRecord]::new($exception, 'WebCmdletWebResponseException', 'InvalidOperation', $null)
                    $record.ErrorDetails = [System.Management.Automation.ErrorDetails]::new('{"code":40301,"error":"forbidden"}')
                    throw $record
                }

                $thrown = $null
                try {
                    Send-NtfyNotification -Server 'https://ntfy.example.com' -Topic 'ops' -Message 'hi' -ErrorAction Stop
                }
                catch {
                    $thrown = $_
                }

                $thrown | Should -Not -BeNullOrEmpty
                $thrown.FullyQualifiedErrorId | Should -Be 'NtfyRequestFailed,Send-NtfyNotification'
                $thrown.ErrorDetails.Message | Should -BeLike '*status code 403*'
                $thrown.ErrorDetails.Message | Should -BeLike '*forbidden*'
            }
        }

        It 'does not emit a result object when the request fails' {
            InModuleScope PSNtfy {
                Mock Invoke-RestMethod {
                    throw [System.Exception]::new('boom')
                }

                $result = @(Send-NtfyNotification `
                    -Server 'https://ntfy.example.com' `
                    -Topic 'ops' `
                    -Message 'This should fail' `
                    -ErrorAction SilentlyContinue 2>$null)

                $result | Should -BeNullOrEmpty
            }
        }
    }
}
