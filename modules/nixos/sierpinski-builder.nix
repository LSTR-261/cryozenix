{
  nix = {
    distributedBuilds = true;
    settings = {
      builders-use-substitutes = true;
      fallback = true;
    };
    buildMachines = [
      {
        hostName = "10.200.4.161";
        sshUser = "nix-ssh";
        sshKey = "/home/lstr-261/.ssh/id_ed25519";
        protocol = "ssh-ng";
        systems = [
          "x86_64-linux"
          "i686-linux"
        ];
        maxJobs = 56;
        speedFactor = 10;
        supportedFeatures = [
          "nixos-test"
          "benchmark"
          "big-parallel"
          "kvm"
        ];
      }
    ];
  };
}
