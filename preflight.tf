# Preflight intentionally runs without consuming its result.
# tflint-ignore: terraform_unused_declarations
data "external" "preflight" {
  program = [
    var.bash_interpreter,
    "${path.module}/scripts/preflight.sh"
  ]
}
