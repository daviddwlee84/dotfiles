#!/usr/bin/env bats
setup() {
  cd "$BATS_TEST_DIRNAME/../.."
}

@test "Orca desktop is gated independently from generic macOS apps" {
  local template=dot_config/homebrew/Brewfile.darwin.tmpl
  local section
  section="$(sed '/^{{ if .installBrewApps/,$d' "$template")"
  [[ "$section" == *'installCodingAgents'* ]]
  [[ "$section" == *'(eq (dig "profile" "" .) "macos")'* ]]
  grep -Fq '# installCodingAgents:' .chezmoiscripts/global/*30_brew_bundle*
  [[ "$section" == *'cask "stablyai/orca/orca"'* ]]
  [[ "$section" == *'stat "/Applications/Orca.app"'* ]]
  grep -Fq '(not (dig "installCodingAgents" false .))' .chezmoiscripts/global/*30_brew_bundle*
}

@test "Linux Orca has pinned server and desktop hashes and a WSL guard" {
  local task=dot_ansible/roles/coding_agents/tasks/orca.yml
  [ "$(grep -Ec '^      (amd64|arm64): [0-9a-f]{64}$' "$task")" -eq 4 ]
  grep -q microsoft "$task"
  grep -q 'bin/orca-ide' "$task"
  grep -q 'coding_agents/tasks/orca.yml' .chezmoiscripts/global/*20_ansible*
}
