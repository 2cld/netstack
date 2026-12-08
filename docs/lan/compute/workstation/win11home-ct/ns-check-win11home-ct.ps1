$vm     = "win11home-ct"

Get-VMProcessor -VMName $vm | Select-Object Count, ExposeVirtualizationExtensions   # 4, True
Get-VMMemory -VMName $vm | Select-Object DynamicMemoryEnabled                      # False
(Get-VMSecurity -VMName $vm).TpmEnabled                                              # True

<# response


#>