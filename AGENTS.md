# Repository instructions

Use master as the default branch for new repositories. Run `git init` without
`-b` so Git honors `init.defaultBranch`. Pass master when a tool requires an
explicit default branch name. Use master as the base branch for pull requests.

Treat `etc/*` as OS- and desktop-environment-independent user preferences.
Compile them into native Nix and Home Manager configuration for every relevant
OS and desktop session in this repo. Keep desktop IDs, schema keys, widget IDs,
and other implementation details in the adapters. When a desktop lacks an
equivalent, use its closest reasonable behavior and record the difference in
[etc/README.md](etc/README.md).

Add only intentional preferences, such as ones set in a setup script, Nix
module, or a relevant dconf setting. Keep the editable files short and
line-oriented. Use [reference/setup](reference/setup) for migration history.
