plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Every stack and module has main.tf, variables.tf and outputs.tf.
rule "terraform_standard_module_structure" {
  enabled = true
}

rule "terraform_naming_convention" {
  enabled = true
}

rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}
