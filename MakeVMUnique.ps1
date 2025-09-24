param (
    [string]$vmName
)

# Проверка VBoxManage
$vboxPath = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
if (-not (Test-Path $vboxPath)) {
    Write-Host "Ошибка: VBoxManage.exe не найден по пути $vboxPath" -ForegroundColor Red
    exit
}

# Если имя VM не указано
if (-not $vmName) {
    $vmName = Read-Host "Введите имя виртуальной машины VirtualBox, которую хотите уникализировать"
    if (-not $vmName) {
        Write-Host "Имя виртуальной машины не указано. Скрипт завершает работу." -ForegroundColor Red
        exit
    }
}

Write-Host "`n=== Начинаем уникализацию виртуальной машины: $vmName ===" -ForegroundColor Cyan

# Включаем EFI и IO APIC
& $vboxPath modifyvm $vmName --firmware efi
& $vboxPath modifyvm $vmName --ioapic on
Write-Host "EFI и IO APIC включены для корректной работы SMBIOS/CPU"

# Функция генерации корректного MAC
function New-MacAddress {
    $rand = -join ((48..57 + 65..70) | Get-Random -Count 6 | % {[char]$_})
    return "080027$rand"
}

# Меняем MAC всех сетевых адаптеров
for ($adapter=1; $adapter -le 4; $adapter++) {
    $mac = New-MacAddress
    & $vboxPath modifyvm $vmName --macaddress$adapter $mac
    Write-Host ("Сетевой адаптер {0} - новый MAC = {1}" -f $adapter, $mac)
}

# Меняем UUID
$newUUID = [guid]::NewGuid().Guid
& $vboxPath modifyvm $vmName --hardwareuuid $newUUID
Write-Host "UUID виртуальной машины установлен на $newUUID"

# Меняем серийники BIOS/материнской платы
$biosSerials = @{
    "DmiSystemSerial" = [guid]::NewGuid().Guid
    "DmiBoardSerial"  = [guid]::NewGuid().Guid
    "DmiSystemUuid"   = [guid]::NewGuid().Guid
}

foreach ($key in $biosSerials.Keys) {
    & $vboxPath setextradata $vmName "VBoxInternal/Devices/pcbios/0/Config/$key" $biosSerials[$key]
    Write-Host "$key установлен на $($biosSerials[$key])"
}

# Меняем SMBIOS/CPU параметры
$cpuSMBIOS = @{
    "VBoxInternal/CPUM/0/IsaExt"           = 1
    "VBoxInternal/Devices/pcbios/0/Config/DmiSystemVendor"  = "Vendor-" + (Get-Random -Maximum 99999)
    "VBoxInternal/Devices/pcbios/0/Config/DmiSystemProduct" = "Product-" + (Get-Random -Maximum 99999)
    "VBoxInternal/Devices/pcbios/0/Config/DmiSystemVersion" = "1." + (Get-Random -Maximum 99)
}

foreach ($key in $cpuSMBIOS.Keys) {
    & $vboxPath setextradata $vmName $key $cpuSMBIOS[$key]
    Write-Host "$key установлен на $($cpuSMBIOS[$key])"
}

Write-Host "`n=== Уникализация завершена! Виртуальная машина готова к установке Windows ===" -ForegroundColor Green
