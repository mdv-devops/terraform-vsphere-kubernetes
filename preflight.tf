data "external" "preflight" {
  program = [
    var.bash_interpreter,
    "${path.module}/scripts/preflight.sh"
  ]
}
