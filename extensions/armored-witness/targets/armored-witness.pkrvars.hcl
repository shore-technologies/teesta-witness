target         = "armored-witness"
family         = "armored-witness"
payload_kind   = "dir"
payload_source = ""
artifacts = [
  "armored-witness-boot.imx",
  "trusted_os.elf",
  "trusted_applet.elf",
  "armory-ums.imx",
]
measurements = [
  "boot_sha256",
  "os_sha256",
  "applet_sha256",
  "recovery_sha256",
]
settings = {
  boot_repo                 = "https://github.com/transparency-dev/armored-witness-boot.git"
  boot_commit               = "3fceeb278c8963d667bf3e0c8ab8785ae2a14501"
  os_repo                   = "https://github.com/transparency-dev/armored-witness-os.git"
  os_commit                 = "4c527d14078ecf3326cbefd4ce758890ed483028"
  applet_repo               = "https://github.com/transparency-dev/armored-witness-applet.git"
  applet_commit             = "3bf383f127bd0aa46cabf648912530957c0ca9f1"
  recovery_repo             = "https://github.com/usbarmory/armory-ums.git"
  recovery_commit           = "74060722c9aa92bbdcf3725ed0d0be4ebe8f8687"
  tamago_version            = "1.25.0"
  recovery_tamago_version   = "1.22.6"
  log_origin                = ""
  ft_log_url                = ""
  ft_bin_url                = ""
  rest_distributor_base_url = "https://api.transparency.dev"
  bastion_addr              = ""
}
cache_volume = "tee-armored-witness-source"
