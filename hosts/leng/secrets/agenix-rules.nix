let
  lstr-261-leng = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqbyIryheVWwKe/TZ1TG1d+zp1HGzSHLLnfMnwKcjMR lstr-261@leng";
  lstr-261-penrose = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDTlNjuqJk//PWn4XaR6CNBwrS/EnuTVk71Yotiprmvs lstr-261@penrose";
  leng = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGUY2avEiCvpyTpaRJK15D6mSzEapDPrG37KqqZBj4lB";
  allKeys = [
    lstr-261-leng
    lstr-261-penrose
    leng
  ];
in
{
  "porkbun-env.age".publicKeys = allKeys;
  "copyparty-pwd.age".publicKeys = allKeys;
  "glance-env.age".publicKeys = allKeys;
  "pocket-id-key.age".publicKeys = allKeys;
  "audiobookshelf-oidc.age".publicKeys = allKeys;
  "forgejo-oidc-id.age".publicKeys = allKeys;
  "forgejo-oidc-secret.age".publicKeys = allKeys;
  "immich-oidc-id.age".publicKeys = allKeys;
  "immich-oidc-secret.age".publicKeys = allKeys;
  "mealie-oidc.age".publicKeys = allKeys;
  "stirling-pdf-oidc.age".publicKeys = allKeys;
  "tinyauth-oidc.age".publicKeys = allKeys;
}
