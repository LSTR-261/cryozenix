let
  lstr-261-leng = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqbyIryheVWwKe/TZ1TG1d+zp1HGzSHLLnfMnwKcjMR lstr-261@leng";
  lstr-261-penrose = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDTlNjuqJk//PWn4XaR6CNBwrS/EnuTVk71Yotiprmvs lstr-261@penrose";
  sierpinski = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDKbb+YEh1ItZghDRQ9RIykLtzLXvWb3TjA59ow8iS4D";
  allKeys = [
    lstr-261-leng
    lstr-261-penrose
    sierpinski
  ];
in
{
  "open-webui-oidc.age".publicKeys = allKeys;
}
