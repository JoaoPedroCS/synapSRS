output "public_ip" {
  description = "IPv4 público da VM (usar no DNS e no SSH)."
  value       = google_compute_address.ip.address
}
