default:
  @just --list

dev:
  sops exec-env .enc.env 'pnpm dev'

runtime:
  nix run .#update-runtimes

prek:
  nix run .#prek
