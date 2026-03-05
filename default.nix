{ pkgs ? import <nixpkgs> { } }:

pkgs.callPackage ./pkgs/qemu-cheri/default.nix { }
