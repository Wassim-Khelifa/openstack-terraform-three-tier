resource "random_password" "db" {
  length  = 20
  special = false
}

locals {
  cloud_init_vars = {
    apt_proxy   = var.apt_proxy
    app_subnet  = var.tiers["app"]
    app_ip      = var.instance_ips["app"]
    db_ip       = var.instance_ips["db"]
    app_port    = var.app_port
    db_password = random_password.db.result
    author      = var.author
  }
}
