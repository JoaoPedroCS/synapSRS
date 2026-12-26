resource "google_compute_address" "ip" {
  name   = "ip-srs"
  region = var.region
}

resource "google_compute_instance" "vm" {
  name         = "vm-srs"
  machine_type = "e2-micro"
  zone         = var.zone
  tags         = ["web"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 30
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.subnet.id

    access_config {
      nat_ip = google_compute_address.ip.address
    }
  }

  metadata = {
    ssh-keys = join("\n", [
      "deploy:${trimspace(file(pathexpand("~/.ssh/id_ecdsa_gcp.pub")))}",
      "deploy:${trimspace(file(pathexpand("~/.ssh/srs-laptop.pub")))}"
    ])
    block-project-ssh-keys = "TRUE"
    enable-oslogin         = "FALSE"
    user-data              = file("${path.module}/cloud-init.yaml")
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
}
