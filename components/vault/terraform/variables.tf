variable "pm_api_url" {
  description = "Proxmox API address"
  type        = string
  default     = "https://192.168.1.2:8006"
}

variable "target_node" {
  description = "Aimed node in Proxmox"
  type        = string
  default     = "malwina"
}

variable "ci_user" {
  description = "Cloud-init user on Vault VM"
  type        = string
  default     = "skni-technical-user"
}

variable "ssh_public_key" {
  description = "SSH public key for VM access"
  type        = string
}

variable "network_bridge" {
  description = "Proxmox network bridge"
  type        = string
}

variable "gateway" {
  description = "Network gateway for Vault VM"
  type        = string
}

variable "vm_name" {
  description = "Name of the Vault VM"
  type        = string
}

variable "vmid" {
  description = "Proxmox VMID for the Vault VM"
  type        = number
}

variable "ip_address" {
  description = "Static IPv4 address with CIDR mask"
  type        = string
}

variable "cores" {
  description = "Number of CPU cores"
  type        = number
}

variable "memory" {
  description = "Memory in MiB"
  type        = number
}

variable "disk_size" {
  description = "Disk size in GiB"
  type        = number
}
