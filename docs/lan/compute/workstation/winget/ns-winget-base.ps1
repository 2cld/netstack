# winget import -i .\base.json --accept-package-agreements --accept-source-agreements

<#


PS C:\Users\ghadmin\Documents\ns-scripts> winget import -i .\dev-docker.json --accept-package-agreements --accept-source-agreements
File does not exist: .\dev-docker.json

PS C:\Users\ghadmin\Documents\ns-scripts> winget import -i .\base.json --accept-package-agreements --accept-source-agreements
(1/3) Found Git [Git.Git] Version 2.56.1
This application is licensed to you by its owner.
Microsoft is not responsible for, nor does it grant any licenses to, third-party packages.
Downloading https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.1/Git-2.56.1-64-bit.exe
Successfully verified installer hash
Starting package install...
Successfully installed

(2/3) Found 7-Zip [7zip.7zip] Version 26.06
This application is licensed to you by its owner.
Microsoft is not responsible for, nor does it grant any licenses to, third-party packages.
Downloading https://github.com/ip7z/7zip/releases/download/26.06/7z2606-x64.msi
Successfully verified installer hash
Starting package install...
Successfully installed

(3/3) Found Google Chrome [Google.Chrome] Version 158.0.8127.89
This application is licensed to you by its owner.
Microsoft is not responsible for, nor does it grant any licenses to, third-party packages.
Downloading https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi
Successfully verified installer hash
Starting package install...
Successfully installed


PS C:\Users\ghadmin\Documents\ns-scripts> 

# Windows Activation

PS C:\WINDOWS\system32> irm https://get.activated.win | iex

Need help? Check our homepage: https://massgrave.dev


PS C:\WINDOWS\system32> 
#>