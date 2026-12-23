{ pkgs, ... }:

{
  home.packages = [
    pkgs.typst
    pkgs.typstyle
    pkgs.tytanic
  ];
}
