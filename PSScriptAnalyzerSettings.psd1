@{
    # windows.ps1 is an interactive installer: colored console output via Write-Host is the point.
    # Short helper names (Ok, Warn, Fail, Say, Step, M) keep the script readable for beginners who open it.
    # No BOM on purpose: the main way to run is `irm ... | iex`, and a BOM there breaks the param() block.
    ExcludeRules = @('PSUseBOMForUnicodeEncodedFile', 'PSAvoidUsingWriteHost', 'PSUseApprovedVerbs', 'PSUseSingularNouns', 'PSAvoidUsingPositionalParameters')
}
