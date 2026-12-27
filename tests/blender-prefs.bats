#!/usr/bin/env bats
# Tests for bin/blender-prefs.

load helpers

setup() {
  setup_sandbox
  # Run a copy of the script from a fake repo, so `save` never touches the real
  # blender/userpref.blend in this repo.
  mkdir -p "$SANDBOX/dotfiles/bin"
  cp "$REPO_ROOT/bin/blender-prefs" "$SANDBOX/dotfiles/bin/"
  prefs="$SANDBOX/dotfiles/bin/blender-prefs"
  repo_file="$SANDBOX/dotfiles/blender/userpref.blend"

  export BLENDER_USER_CONFIG="$SANDBOX/blender-config"
  mkdir -p "$BLENDER_USER_CONFIG"
}

teardown() { teardown_sandbox; }

@test "save copies Blender's preferences into the repo" {
  echo "my prefs" >"$BLENDER_USER_CONFIG/userpref.blend"
  run "$prefs" save
  [ "$status" -eq 0 ]
  [[ "$output" == "saved "* ]]
  [ "$(cat "$repo_file")" = "my prefs" ]
}

@test "save twice changes nothing the second time" {
  echo "my prefs" >"$BLENDER_USER_CONFIG/userpref.blend"
  "$prefs" save >/dev/null
  run "$prefs" save
  [ "$status" -eq 0 ]
  [[ "$output" == "already up to date: "* ]]
}

@test "save with no saved preferences: exit 1" {
  run "$prefs" save
  [ "$status" -eq 1 ]
  [[ "$output" == *"no saved preferences"* ]]
}

@test "restore copies the repo's preferences into Blender and backs up the old file" {
  mkdir -p "$(dirname "$repo_file")"
  echo "repo prefs" >"$repo_file"
  echo "old prefs" >"$BLENDER_USER_CONFIG/userpref.blend"
  run "$prefs" restore
  [ "$status" -eq 0 ]
  [ "$(cat "$BLENDER_USER_CONFIG/userpref.blend")" = "repo prefs" ]
  backup="$(find "$HOME/.dotfiles-backup" -name userpref.blend)"
  [ "$(cat "$backup")" = "old prefs" ]
}

@test "restore into a config folder that doesn't exist yet creates it" {
  mkdir -p "$(dirname "$repo_file")"
  echo "repo prefs" >"$repo_file"
  export BLENDER_USER_CONFIG="$SANDBOX/new/config"
  run "$prefs" restore
  [ "$status" -eq 0 ]
  [ "$(cat "$BLENDER_USER_CONFIG/userpref.blend")" = "repo prefs" ]
}

@test "restore with nothing in the repo: exit 1" {
  run "$prefs" restore
  [ "$status" -eq 1 ]
  [[ "$output" == *"nothing to restore"* ]]
}

@test "--dry-run changes nothing" {
  echo "my prefs" >"$BLENDER_USER_CONFIG/userpref.blend"
  run "$prefs" save --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"would run: cp"* ]]
  [ ! -e "$repo_file" ]
}

@test "picks the newest version folder (5.10 is newer than 5.9)" {
  unset BLENDER_USER_CONFIG
  stub_command uname 'echo Linux'
  export XDG_CONFIG_HOME="$SANDBOX/xdg"
  mkdir -p "$XDG_CONFIG_HOME/blender/5.9/config" "$XDG_CONFIG_HOME/blender/5.10/config"
  echo "5.9" >"$XDG_CONFIG_HOME/blender/5.9/config/userpref.blend"
  echo "5.10" >"$XDG_CONFIG_HOME/blender/5.10/config/userpref.blend"
  run "$prefs" save
  [ "$status" -eq 0 ]
  [ "$(cat "$repo_file")" = "5.10" ]
}

@test "--version picks a specific version folder" {
  unset BLENDER_USER_CONFIG
  stub_command uname 'echo Linux'
  export XDG_CONFIG_HOME="$SANDBOX/xdg"
  mkdir -p "$XDG_CONFIG_HOME/blender/5.9/config" "$XDG_CONFIG_HOME/blender/5.10/config"
  echo "5.9" >"$XDG_CONFIG_HOME/blender/5.9/config/userpref.blend"
  echo "5.10" >"$XDG_CONFIG_HOME/blender/5.10/config/userpref.blend"
  run "$prefs" save --version 5.9
  [ "$status" -eq 0 ]
  [ "$(cat "$repo_file")" = "5.9" ]
}

@test "--help prints usage and exits 0" {
  run "$prefs" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage"* ]]
}

@test "no command: usage error, exit 2" {
  run "$prefs"
  [ "$status" -eq 2 ]
  [[ "$output" == *"Usage"* ]]
}

@test "an unknown option is a usage error (exit 2)" {
  run "$prefs" save --bogus
  [ "$status" -eq 2 ]
}
