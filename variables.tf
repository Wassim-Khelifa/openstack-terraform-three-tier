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
