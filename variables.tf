variable "cloud" {
  description = "Cloud name in clouds.yaml"
  type        = string
  default     = "devstack-admin"
}

variable "external_network" {
  description = "Name of the external network"
  type        = string
  default     = "public"
}

variable "dns_servers" {
  description = "DNS servers given to instances"
  type        = list(string)
  default     = ["8.8.8.8"]
}

variable "tiers" {
  description = "One network and subnet per tier"
  type        = map(string)
  default = {
    web = "10.0.1.0/24"
    app = "10.0.2.0/24"
    db  = "10.0.3.0/24"
  }
}

variable "admin_cidr" {
  description = "Where SSH to the web tier is allowed from (the Ubuntu host)"
  type        = string
  default     = "172.24.4.1/32"
}

variable "app_port" {
  description = "Port the application API listens on"
  type        = number
  default     = 5000
}

variable "image_name" {
  description = "Glance image used by all instances"
  type        = string
  default     = "ubuntu-24.04-minimal"
}

variable "instance_ram_mb" {
  description = "RAM per instance"
  type        = number
  default     = 512
}

variable "ssh_public_key_path" {
  description = "Public key injected into the instances"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "instance_ips" {
  description = "Fixed private IP of each tier's instance"
  type        = map(string)
  default = {
    web = "10.0.1.10"
    app = "10.0.2.10"
    db  = "10.0.3.10"
  }
}

variable "apt_proxy" {
  description = "Package proxy on the Ubuntu host (apt-cacher-ng)"
  type        = string
  default     = "http://172.24.4.1:3142"
}

variable "author" {
  description = "Name shown on the web page"
  type        = string
  default     = "Wassim Khalifa"
}
