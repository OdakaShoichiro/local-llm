# Shared setup for repository scripts. The caller must define REPO_ROOT first.

if ! command -v mise >/dev/null 2>&1; then
  print -u2 "error: mise is required; install mise before running repository scripts"
  return 1
fi

MISE_ENV_SCRIPT="$(mise env -C "$REPO_ROOT" -s zsh)" || {
  print -u2 "error: mise could not load $REPO_ROOT/mise.toml"
  print -u2 "hint: run 'mise trust $REPO_ROOT' once if mise asks for project trust"
  return 1
}
eval "$MISE_ENV_SCRIPT"

